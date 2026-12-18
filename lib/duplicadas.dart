import 'package:material_ui/material_ui.dart';

import 'assinaturas.dart';
import 'cartao.dart';
import 'dados.dart';
import 'tema.dart';

// ======================= Compras repetidas =======================
//
// Antes de lançar compras novas no cartão, procura parecidas nas compras que já
// estão lá e nas Assinaturas. A pessoa escolhe qual manter, como no Windows
// quando tem arquivo repetido. Uma assinatura nunca é apagada por aqui.

/// Compra pronta para salvar: (id, campos).
typedef CompraNova = (String, Map<String, dynamic>);

enum Manter { existente, nova, duas }

class Repetida {
  /// Posição da compra nova na lista que está entrando.
  final int indice;
  final CompraNova nova;

  /// Compra ou assinatura que já estava no app.
  final Item existente;
  final DateTime quando;
  Manter escolha = Manter.existente;
  Repetida(this.indice, this.nova, this.existente, this.quando);
  bool get assinatura => existente.tipo == Tipo.assinatura;
}

const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'é': 'e', 'ê': 'e', 'í': 'i', //
  'ó': 'o', 'ô': 'o', 'õ': 'o', 'ú': 'u', 'ü': 'u', 'ç': 'c',
};

List<String> _palavras(String s) => s
    .toLowerCase()
    .split('')
    .map((c) => _acentos[c] ?? c)
    .join()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((p) => p.isNotEmpty)
    .toList();

/// "Netflix.com" e "Netflix", "Mercadolivre*Loja" e "Mercado Livre (Loja)" são parecidos.
bool nomeParecido(String a, String b) {
  final pa = _palavras(a), pb = _palavras(b);
  final ja = pa.join(), jb = pb.join();
  if (ja.isEmpty || jb.isEmpty) return false;
  if (ja == jb) return true;
  final (menor, maior) = ja.length <= jb.length ? (ja, jb) : (jb, ja);
  if (menor.length >= 4 && maior.contains(menor)) return true;
  final sa = pa.where((p) => p.length >= 4).toSet(), sb = pb.where((p) => p.length >= 4).toSet();
  return sa.intersection(sb).isNotEmpty;
}

/// Procura repetidas. Cada compra (ou cobrança de assinatura) que já existe
/// só casa com uma nova: duas compras iguais de verdade não somem.
List<Repetida> acharRepetidas(
  Item cartao,
  List<CompraNova> novas, {
  required Iterable<Item> compras,
  required Iterable<Item> assinaturas,
}) {
  final ids = novas.map((n) => n.$1).toSet();
  // Mesmo id = a mesma linha colada de novo: só regrava, não precisa perguntar.
  final jaTem = compras.where((c) => c.txt('cartao') == cartao.id && !ids.contains(c.id)).toList();
  final subs = assinaturas.where((s) => s.txt('cartao') == cartao.id).toList();
  final regravadas = compras.map((c) => c.id).toSet().intersection(ids);
  final usadas = <String>{};
  final r = <Repetida>[];

  for (var i = 0; i < novas.length; i++) {
    final nova = novas[i];
    if (regravadas.contains(nova.$1)) continue;
    final n = Item(nova.$1, nova.$2);
    final dia = dataDe(n.data);
    final parcelas = parcelasDe(n);
    Repetida? achou;

    // 1) Assinaturas: só compra à vista, perto do dia da cobrança. O valor pode
    // variar um pouco (assinatura em dólar).
    if (parcelas == 1 && n.valor('valor') > 0) {
      for (final s in subs) {
        final v = s.valor('valor');
        if ((v - n.valor('valor')).abs() > v * 0.1 + 0.005 || !nomeParecido(s.titulo, n.titulo)) continue;
        final desde = s.txt('desde').isNotEmpty ? dataDe(s.txt('desde')) : dataDe(hoje());
        for (final d in cobrancasEntre(
          s,
          DateTime(dia.year, dia.month, dia.day - 4),
          DateTime(dia.year, dia.month, dia.day + 4),
        )) {
          // Antes do mês do cadastro a assinatura não entra na fatura: não é repetida.
          if (d.isBefore(DateTime(desde.year, desde.month))) continue;
          // Precisa cair na mesma fatura, senão tirar a nova mudaria o total.
          if (faturaDaData(cartao, d) != faturaDaData(cartao, dia)) continue;
          if (!usadas.add('${s.id}_${iso(d)}')) continue;
          achou = Repetida(i, nova, s, d);
          break;
        }
        if (achou != null) break;
      }
    }

    // 2) Compras já lançadas: nome parecido, mesmo valor e data próxima
    // (parceladas: mesmas parcelas, começando na mesma fatura).
    if (achou == null) {
      for (final c in jaTem) {
        if (usadas.contains(c.id) || parcelasDe(c) != parcelas) continue;
        if ((c.valor('valor') - n.valor('valor')).abs() > 0.011 * parcelas) continue;
        final dc = dataDe(c.data);
        final perto = parcelas > 1
            ? faturaDaData(cartao, dc) == faturaDaData(cartao, dia)
            : (dc.difference(dia).inHours.abs() <= 3 * 24 + 1);
        if (!perto || !nomeParecido(c.titulo, n.titulo)) continue;
        usadas.add(c.id);
        achou = Repetida(i, nova, c, dc);
        break;
      }
    }
    if (achou != null) r.add(achou);
  }
  return r;
}

/// O que salvar e o que apagar, depois das escolhas.
({List<CompraNova> salvar, List<String> apagar}) aplicarEscolhas(List<CompraNova> novas, List<Repetida> repetidas) {
  final fora = {
    for (final r in repetidas)
      if (r.escolha == Manter.existente) r.indice,
  };
  return (
    salvar: [
      for (var i = 0; i < novas.length; i++)
        if (!fora.contains(i)) novas[i],
    ],
    apagar: [
      for (final r in repetidas)
        if (r.escolha == Manter.nova && !r.assinatura) r.existente.id,
    ],
  );
}

/// Confere e, se achar repetidas, pergunta. Salva o resultado.
/// Devolve quantas entraram, ou null se a pessoa cancelou (nada muda).
Future<int?> lancarConferindo(BuildContext context, Item cartao, List<CompraNova> novas) async {
  final repetidas = acharRepetidas(
    cartao,
    novas,
    compras: Dados.i.doTipo(Tipo.compraCartao),
    assinaturas: Dados.i.doTipo(Tipo.assinatura),
  );
  if (repetidas.isNotEmpty) {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TelaRepetidas(repetidas),
    );
    if (ok != true) return null;
  }
  final r = aplicarEscolhas(novas, repetidas);
  for (final (id, d) in r.salvar) {
    await Dados.i.salvar(id, d);
  }
  if (r.apagar.isNotEmpty) await Dados.i.apagarVarios(r.apagar);
  return r.salvar.length;
}

class TelaRepetidas extends StatefulWidget {
  final List<Repetida> repetidas;
  const TelaRepetidas(this.repetidas, {super.key});
  @override
  State<TelaRepetidas> createState() => _TelaRepetidasState();
}

class _TelaRepetidasState extends State<TelaRepetidas> {
  void _todas(Manter m) => setState(() {
    for (final r in widget.repetidas) {
      // Assinatura fica sempre, a não ser que a pessoa mude uma por uma.
      if (!r.assinatura) r.escolha = m;
    }
  });

  Widget _lado(String rotulo, String nome, double valor, String detalhe, bool fica) => Expanded(
    child: Opacity(
      opacity: fica ? 1 : 0.45,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Cores.cartao2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fica ? Cores.destaque : linhaFina, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo, style: const TextStyle(color: Cores.apagado, fontSize: 12)),
            const SizedBox(height: 2),
            Text(
              nome,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(reais(valor)),
            Text(detalhe, style: const TextStyle(color: Cores.apagado, fontSize: 12)),
          ],
        ),
      ),
    ),
  );

  Widget _opcao(Repetida r, Manter m, String texto) => ChoiceChip(
    label: Text(texto, style: const TextStyle(fontSize: 12.5)),
    selected: r.escolha == m,
    showCheckmark: false,
    selectedColor: Cores.destaque.withValues(alpha: 0.18),
    side: BorderSide(color: r.escolha == m ? Cores.destaque : linhaFina, width: 0.8),
    onSelected: (_) => setState(() => r.escolha = m),
  );

  Widget _linha(Repetida r) {
    final n = Item(r.nova.$1, r.nova.$2);
    String parc(Item i) => parcelasDe(i) > 1 ? ' · ${parcelasDe(i)}x' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _lado(
                r.assinatura ? 'Na aba Assinaturas' : 'Já está no cartão',
                r.existente.titulo,
                r.existente.valor('valor'),
                '${diaMes(iso(r.quando))}${r.assinatura ? '' : parc(r.existente)}',
                r.escolha != Manter.nova,
              ),
              const SizedBox(width: 8),
              _lado('Nova', n.titulo, n.valor('valor'), '${diaMes(n.data)}${parc(n)}', r.escolha != Manter.existente),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _opcao(r, Manter.existente, r.assinatura ? 'Manter a da assinatura' : 'Manter a que já existe'),
              if (!r.assinatura) _opcao(r, Manter.nova, 'Manter a nova'),
              _opcao(r, Manter.duas, 'Manter as duas'),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rs = widget.repetidas;
    final compras = rs.where((r) => !r.assinatura).length;
    return AlertDialog(
      title: Text(rs.length == 1 ? 'Talvez esta seja repetida' : 'Talvez ${rs.length} sejam repetidas'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Escolha qual você quer manter.', style: TextStyle(color: Cores.apagado)),
              if (compras > 1) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Nas $compras compras:', style: const TextStyle(fontSize: 13)),
                    TextButton(onPressed: () => _todas(Manter.existente), child: const Text('As que já existem')),
                    TextButton(onPressed: () => _todas(Manter.nova), child: const Text('As novas')),
                    TextButton(onPressed: () => _todas(Manter.duas), child: const Text('As duas')),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              for (final r in rs) _linha(r),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continuar')),
      ],
    );
  }
}
