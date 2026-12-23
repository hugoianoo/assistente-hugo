import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'assinaturas.dart';
import 'comum.dart';
import 'dados.dart';
import 'duplicadas.dart';
import 'tema.dart';

// ======================= Contas da fatura =======================
//
// A fatura é identificada pelo mês do vencimento ("aaaa-mm").
// Compras feitas antes do fechamento entram nessa fatura; no dia do
// fechamento ou depois, vão para a seguinte. Parcelada: uma parcela por fatura.

int _diaDe(Item c, String k, int padrao) {
  final v = numero(c.d[k]).toInt();
  return v < 1 ? padrao : v.clamp(1, 31);
}

int fechaDia(Item c) => _diaDe(c, 'fecha', 1);
int venceDia(Item c) => _diaDe(c, 'vence', 10);

DateTime _noMes(int ano, int mes, int dia) {
  final ultimo = DateTime(ano, mes + 1, 0).day;
  return DateTime(ano, mes, dia > ultimo ? ultimo : dia);
}

String _somarMes(String mes, int n) {
  final d = DateTime(int.parse(mes.substring(0, 4)), int.parse(mes.substring(5, 7)) + n);
  return mesDe(d);
}

/// Vencimento da fatura do mês.
DateTime vencimentoFatura(Item c, String mes) =>
    _noMes(int.parse(mes.substring(0, 4)), int.parse(mes.substring(5, 7)), venceDia(c));

/// Fechamento da fatura do mês (no mesmo mês se fecha antes do vencimento; senão no mês anterior).
DateTime fechamentoFatura(Item c, String mes) {
  final m = fechaDia(c) < venceDia(c) ? mes : _somarMes(mes, -1);
  return _noMes(int.parse(m.substring(0, 4)), int.parse(m.substring(5, 7)), fechaDia(c));
}

/// Em qual fatura (mês do vencimento) cai uma compra feita no dia [d].
String faturaDaData(Item c, DateTime d) {
  var m = mesDe(d);
  // anda até achar a fatura cujo fechamento é depois da compra
  for (var i = 0; i < 3; i++) {
    if (d.isBefore(fechamentoFatura(c, m))) {
      if (!d.isBefore(fechamentoFatura(c, _somarMes(m, -1)))) return m;
      m = _somarMes(m, -1);
    } else {
      m = _somarMes(m, 1);
    }
  }
  return m;
}

int parcelasDe(Item compra) => numero(compra.d['parcelas']).toInt().clamp(1, 48);

/// Um item da fatura: (descrição, valor, detalhe, compra ou assinatura).
typedef LinhaFatura = (String, double, String, Item);

/// Tudo o que cai na fatura do cartão naquele mês.
/// Com [assinaturasAte], só entram as assinaturas cobradas até esse dia.
List<LinhaFatura> itensDaFatura(Item cartao, String mes, {DateTime? assinaturasAte}) {
  final r = <LinhaFatura>[];
  for (final c in Dados.i.doTipo(Tipo.compraCartao).where((e) => e.txt('cartao') == cartao.id)) {
    final n = parcelasDe(c);
    final primeira = faturaDaData(cartao, dataDe(c.data));
    for (var k = 0; k < n; k++) {
      if (_somarMes(primeira, k) == mes) {
        r.add((c.titulo, c.valor('valor') / n, n > 1 ? 'Parcela ${k + 1}/$n · ${diaMes(c.data)}' : diaMes(c.data), c));
      }
    }
  }
  final de = fechamentoFatura(cartao, _somarMes(mes, -1)), ate = fechamentoFatura(cartao, mes);
  for (final s in Dados.i.doTipo(Tipo.assinatura).where((e) => e.txt('cartao') == cartao.id)) {
    final desde = s.txt('desde').isNotEmpty ? dataDe(s.txt('desde')) : dataDe(hoje());
    final inicio = DateTime(desde.year, desde.month);
    for (final d in cobrancasEntre(s, de, ate.subtract(const Duration(days: 1)))) {
      if (d.isBefore(inicio)) continue;
      if (assinaturasAte != null && d.isAfter(assinaturasAte)) continue;
      r.add((s.titulo, s.valor('valor'), 'Assinatura · ${diaMes(iso(d))}', s));
    }
  }
  return r;
}

double totalFatura(Item cartao, String mes) => itensDaFatura(cartao, mes).fold(0, (s, e) => s + e.$2);

/// O pagamento da fatura (lançado em Meus gastos), se já pagou.
Item? pagamentoFatura(Item cartao, String mes) => Dados.i.pegar('fatura_${cartao.id}_$mes');

/// Fatura que venceu antes de o cartão ser cadastrado aqui: já foi resolvida fora do app.
bool antesDoCadastro(Item cartao, String mes) {
  final criado = numero(cartao.d['criado']).toInt();
  final c = criado > 0 ? DateTime.fromMillisecondsSinceEpoch(criado) : dataDe(hoje());
  return vencimentoFatura(cartao, mes).isBefore(DateTime(c.year, c.month, c.day));
}

/// Fatura em que a aba abre: a aberta agora, ou a anterior se já fechou e falta pagar.
String faturaInicial(Item cartao) {
  final atual = faturaDaData(cartao, dataDe(hoje()));
  final anterior = _somarMes(atual, -1);
  final falta =
      !antesDoCadastro(cartao, anterior) &&
      pagamentoFatura(cartao, anterior) == null &&
      totalFatura(cartao, anterior) > 0;
  return falta ? anterior : atual;
}

/// Limite usado: tudo das faturas ainda não pagas (da fatura aberta em diante).
/// Parcelas futuras de compras contam; assinatura só conta depois de cobrada.
/// Fatura que venceu antes de o cartão ser cadastrado aqui não conta: ela já
/// foi resolvida fora do app (uma compra 10/18 traz parcelas antigas junto).
double limiteUsado(Item cartao) {
  final hojeD = dataDe(hoje());
  final atual = faturaDaData(cartao, hojeD);
  var usado = 0.0;
  for (var k = -2; k <= 48; k++) {
    final m = _somarMes(atual, k);
    if (pagamentoFatura(cartao, m) != null) continue;
    if (antesDoCadastro(cartao, m)) continue;
    usado += itensDaFatura(cartao, m, assinaturasAte: hojeD).fold<double>(0, (s, e) => s + e.$2);
  }
  return usado;
}

// ======================= Tela =======================

class TelaCartao extends StatefulWidget {
  const TelaCartao({super.key});
  @override
  State<TelaCartao> createState() => _TelaCartaoState();
}

class _TelaCartaoState extends State<TelaCartao> {
  /// Mês da fatura na tela. É só desta aba: não mexe no mês das outras.
  String? _mes;

  void _mudar(String atual, int n) => setState(() => _mes = _somarMes(atual, n));

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = w < 600 ? 16.0 : 40.0;
    final cartoes = Dados.i.doTipo(Tipo.cartao)..sort((a, b) => numero(a.d['criado']).compareTo(numero(b.d['criado'])));
    if (_mes == null && cartoes.isNotEmpty) _mes = (cartoes.map(faturaInicial).toList()..sort()).first;
    final mes = _mes ?? mesDe(DateTime.now());
    return ListView(
      padding: EdgeInsets.fromLTRB(h, 12, h, 100),
      children: [
        Cabecalho(
          'Cartão de crédito',
          acoes: [Paginador('Fatura de ${nomeMes(dataDe('$mes-01'))}', () => _mudar(mes, -1), () => _mudar(mes, 1))],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (cartoes.isNotEmpty) Botao('+ Compra', () => editarCompra(context)),
            if (cartoes.isNotEmpty) Botao('Colar compras', () => colarCompras(context)),
            Botao('+ Cartão', () => editarCartao(context)),
          ],
        ),
        const SizedBox(height: 8),
        if (cartoes.isEmpty) ...[
          const SizedBox(height: 8),
          const Vazio('Cadastre seu cartão: nome, limite, dia de fechamento e de vencimento.'),
        ],
        for (final c in cartoes) _Cartao(c, mes, key: ValueKey(c.id)),
      ],
    );
  }
}

class _Cartao extends StatefulWidget {
  final Item c;
  final String mes;
  const _Cartao(this.c, this.mes, {super.key});
  @override
  State<_Cartao> createState() => _CartaoState();
}

class _CartaoState extends State<_Cartao> {
  Item get c => widget.c;
  String get mes => widget.mes;

  /// Compras marcadas para apagar, como no WhatsApp. null = não está selecionando.
  Set<String>? _marcadas;

  void _marcar(String id) => setState(() {
    final m = _marcadas ??= {};
    if (!m.remove(id)) m.add(id);
  });

  /// Barra que aparece enquanto seleciona: quantas, marcar todas, cancelar e apagar.
  Widget _barraSelecao(Set<String> marcadas, Set<String> daFatura, Set<String> todas) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: Cores.lateral, borderRadius: BorderRadius.circular(14)),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Text(
          marcadas.length == 1 ? '1 marcada' : '${marcadas.length} marcadas',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        TextButton(
          onPressed: daFatura.isEmpty ? null : () => setState(() => _marcadas = {...daFatura}),
          child: const Text('Só desta fatura'),
        ),
        TextButton(
          onPressed: () => setState(() => _marcadas = {...todas}),
          child: Text('Selecionar todas (${todas.length})'),
        ),
        TextButton(
          onPressed: () => setState(() => _marcadas = null),
          child: const Text('Cancelar', style: TextStyle(color: Cores.texto)),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Cores.vermelho),
          onPressed: marcadas.isEmpty
              ? null
              : () async {
                  final apagou = await _apagarCompras(context, c, marcadas.toList());
                  if (apagou && mounted) setState(() => _marcadas = null);
                },
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Apagar'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final todas = comprasDoCartao(c, Dados.i.doTipo(Tipo.compraCartao)).map((e) => e.id).toSet();
    final selecionando = _marcadas != null && todas.isNotEmpty;
    final marcadas = (_marcadas ?? const <String>{}).intersection(todas);
    final itens = itensDaFatura(c, mes)..sort((a, b) => a.$1.compareTo(b.$1));
    final total = itens.fold<double>(0, (s, e) => s + e.$2);
    final pago = pagamentoFatura(c, mes);
    final venc = vencimentoFatura(c, mes);
    final fech = fechamentoFatura(c, mes);
    final hojeD = dataDe(hoje());
    final limite = c.valor('limite');
    final usado = limiteUsado(c);
    final dif = venc.difference(hojeD).inDays;

    String situacao;
    Color corSit;
    if (pago != null) {
      situacao = 'Paga em ${diaMes(pago.data)} · ${reais(pago.valor('valor'))}';
      corSit = Cores.verde;
    } else if (antesDoCadastro(c, mes)) {
      situacao = 'De antes do cadastro · não entra na conta';
      corSit = Cores.apagado;
    } else if (dif < 0) {
      situacao = 'Atrasada · venceu dia ${venc.day}';
      corSit = Cores.vermelho;
    } else if (hojeD.isBefore(fech)) {
      situacao = 'Aberta · fecha dia ${fech.day}/${fech.month}';
      corSit = Cores.apagado;
    } else {
      situacao = dif == 0
          ? 'Fechada · vence hoje'
          : (dif == 1 ? 'Fechada · vence amanhã' : 'Fechada · vence dia ${venc.day}');
      corSit = dif <= 1 ? Cores.amarelo : Cores.apagado;
    }

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Cores.cartao2, Cores.cartao],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: linhaFina, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => editarCartao(context, c),
            child: Row(
              children: [
                const Icon(Icons.credit_card_rounded, color: Cores.destaque),
                const SizedBox(width: 10),
                Expanded(child: Text(c.titulo, style: estiloTitulo(20))),
                Text(
                  'Fecha dia ${fechaDia(c)} · vence dia ${venceDia(c)}',
                  style: const TextStyle(color: Cores.apagado, fontSize: 13),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.edit_outlined, size: 16, color: Cores.apagado),
              ],
            ),
          ),
          if (limite > 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text('Limite usado', style: TextStyle(color: Cores.apagado, fontSize: 13)),
                ),
                Text('${reais(usado)} de ${reais(limite)}', style: const TextStyle(fontSize: 13)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (usado / limite).clamp(0.0, 1.0),
                minHeight: 8,
                color: usado / limite > 0.8 ? Cores.vermelho : Cores.destaque,
                backgroundColor: Cores.lateral,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Disponível ${reais((limite - usado).clamp(0, limite))}',
              style: const TextStyle(color: Cores.apagado, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Fatura de ${nomeMes(dataDe('$mes-01'))}',
                    style: const TextStyle(color: Cores.apagado, fontSize: 13),
                  ),
                  Valor(total, Cores.texto, tamanho: 30),
                  Text(
                    situacao,
                    style: TextStyle(color: corSit, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              if (pago == null)
                FilledButton.icon(
                  onPressed: () => _pagarFatura(context, c, mes, total),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Paguei a fatura'),
                )
              else
                TextButton(
                  onPressed: () => apagarComDesfazer(context, pago.id),
                  child: const Text('Desfazer pagamento'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: linhaFina, height: 1),
          const SizedBox(height: 6),
          if (itens.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('Nada nesta fatura.', style: TextStyle(color: Cores.apagado)),
            ),
          if (selecionando)
            _barraSelecao(marcadas, {
              for (final e in itens)
                if (e.$4.tipo == Tipo.compraCartao) e.$4.id,
            }, todas),
          for (final (titulo, valor, detalhe, item) in itens)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              // Segurar em uma compra começa a seleção; depois é só tocar nas outras.
              onLongPress: item.tipo == Tipo.compraCartao ? () => _marcar(item.id) : null,
              onTap: selecionando
                  ? (item.tipo == Tipo.compraCartao ? () => _marcar(item.id) : null)
                  : () =>
                        item.tipo == Tipo.compraCartao ? editarCompra(context, item) : editarAssinatura(context, item),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    if (selecionando && item.tipo == Tipo.compraCartao)
                      Icon(
                        marcadas.contains(item.id) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                        size: 20,
                        color: marcadas.contains(item.id) ? Cores.destaque : Cores.apagado,
                      )
                    else
                      Icon(
                        item.tipo == Tipo.assinatura ? Icons.autorenew_rounded : Icons.shopping_bag_outlined,
                        size: 18,
                        color: Cores.apagado,
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w500)),
                          Text(detalhe, style: const TextStyle(fontSize: 12.5, color: Cores.apagado)),
                        ],
                      ),
                    ),
                    Valor(valor, Cores.texto),
                  ],
                ),
              ),
            ),
          if (todas.isNotEmpty && !selecionando)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _marcadas = {}),
                style: TextButton.styleFrom(foregroundColor: Cores.vermelho),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Apagar compras'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Só as compras lançadas neste cartão (assinaturas e pagamentos ficam de fora).
List<Item> comprasDoCartao(Item cartao, Iterable<Item> itens) =>
    itens.where((e) => e.tipo == Tipo.compraCartao && e.txt('cartao') == cartao.id).toList();

/// Confirma e apaga as compras marcadas. Devolve true se apagou.
Future<bool> _apagarCompras(BuildContext context, Item c, List<String> ids) async {
  final quantas = ids.length == 1 ? '1 compra' : '${ids.length} compras';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Apagar $quantas do ${c.titulo}?'),
      content: const Text(
        'Tem certeza? Depois não tem como reverter. Compra parcelada sai inteira, de todos os meses.\n\n'
        'O cartão, as assinaturas e as faturas já pagas continuam.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Cores.vermelho),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Sim, apagar'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await Dados.i.apagarVarios(ids);
    if (context.mounted) aviso(context, 'Pronto! Compras apagadas do ${c.titulo}.');
    return true;
  } catch (_) {
    if (context.mounted) aviso(context, 'Não consegui apagar tudo. Confira a internet e tente de novo.');
    return false;
  }
}

Future<void> _pagarFatura(BuildContext context, Item c, String mes, double total) async {
  final valor = TextEditingController(text: total.toStringAsFixed(2).replaceAll('.', ','));
  final v = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Fatura ${c.titulo}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total da fatura no app: ${reais(total)}', style: const TextStyle(color: Cores.apagado)),
          const SizedBox(height: 4),
          const Text('Quanto você pagou de verdade?', style: TextStyle(color: Cores.apagado)),
          const SizedBox(height: 12),
          TextField(
            controller: valor,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: 'R\$ '),
            onSubmitted: (_) => Navigator.pop(ctx, numero(valor.text)),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, numero(valor.text)), child: const Text('Paguei')),
      ],
    ),
  );
  if (v == null || v <= 0) return;
  final data = hoje().startsWith(mes) ? hoje() : iso(vencimentoFatura(c, mes));
  await Dados.i.salvar('fatura_${c.id}_$mes', {
    't': Tipo.gastoPessoal,
    'desc': 'Fatura ${c.titulo}',
    'cat': 'Cartão de crédito',
    'valor': v,
    'data': data,
  });
  if (context.mounted) aviso(context, 'Fatura paga: ${reais(v)} foi para Meus gastos.');
}

// ======================= Formulários =======================

String _dinheiro(Item? i, String k) =>
    i != null && i.valor(k) > 0 ? i.valor(k).toStringAsFixed(2).replaceAll('.', ',') : '';

Widget _escolhaDia(String rotulo, int valor, ValueChanged<int> mudar) => DropdownButtonFormField<int>(
  initialValue: valor,
  decoration: InputDecoration(labelText: rotulo),
  items: [for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('$d'))],
  onChanged: (v) => mudar(v ?? valor),
);

Future<void> editarCartao(BuildContext context, [Item? c]) async {
  final nome = TextEditingController(text: c?.titulo ?? '');
  final limite = TextEditingController(text: _dinheiro(c, 'limite'));
  var fecha = c != null ? fechaDia(c) : 3, vence = c != null ? venceDia(c) : 10;
  String? erro;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: Text(c == null ? 'Novo cartão' : 'Editar cartão'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: c == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nome (ex.: Nubank)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: limite,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Limite', prefixText: 'R\$ '),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _escolhaDia('Dia do fechamento', fecha, (v) => mudar(() => fecha = v))),
                  const SizedBox(width: 10),
                  Expanded(child: _escolhaDia('Dia do vencimento', vence, (v) => mudar(() => vence = v))),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Um dia antes do vencimento, ao meio-dia, chega um aviso.',
                style: TextStyle(color: Cores.apagado, fontSize: 12.5),
              ),
              if (erro != null) ...[
                const SizedBox(height: 8),
                Text(erro!, style: const TextStyle(color: Cores.vermelho)),
              ],
            ],
          ),
        ),
        actions: [
          if (c != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'apagar'),
              child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (nome.text.trim().isEmpty) {
                mudar(() => erro = 'Coloque o nome do cartão.');
                return;
              }
              Navigator.pop(ctx, 'salvar');
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (r == 'apagar') {
    await apagarComDesfazer(context, c!.id);
  } else if (r == 'salvar') {
    final n = nome.text.trim();
    await Dados.i.salvar(c?.id, {
      ...?c?.d,
      't': Tipo.cartao,
      'titulo': n[0].toUpperCase() + n.substring(1),
      'limite': numero(limite.text),
      'fecha': fecha,
      'vence': vence,
      'criado': c?.d['criado'] ?? DateTime.now().millisecondsSinceEpoch,
    });
  }
}

/// Escolha do cartão em botõezinhos.
class EscolhaCartao extends StatelessWidget {
  final String? atual;
  final ValueChanged<String?> aoEscolher;
  final bool permiteNenhum;
  const EscolhaCartao(this.atual, this.aoEscolher, {super.key, this.permiteNenhum = false});
  @override
  Widget build(BuildContext context) {
    final cartoes = Dados.i.doTipo(Tipo.cartao);
    Widget chip(String? id, String nome) => FilterChip(
      label: Text(nome, style: const TextStyle(fontSize: 13)),
      selected: id == atual,
      checkmarkColor: Cores.destaque,
      selectedColor: Cores.destaque.withValues(alpha: 0.18),
      side: BorderSide(color: id == atual ? Cores.destaque : linhaFina, width: 0.8),
      shape: const StadiumBorder(),
      onSelected: (_) => aoEscolher(id),
    );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [if (permiteNenhum) chip(null, 'Nenhum'), for (final c in cartoes) chip(c.id, c.titulo)],
    );
  }
}

/// [ini]: campos já preenchidos (vindos da voz) de uma compra nova.
Future<void> editarCompra(BuildContext context, [Item? c, Map<String, dynamic>? ini]) async {
  final cartoes = Dados.i.doTipo(Tipo.cartao);
  if (cartoes.isEmpty) return;
  final v0 = c ?? Item('', ini ?? const {});
  final nome = TextEditingController(text: v0.titulo);
  final valor = TextEditingController(text: _dinheiro(v0, 'valor'));
  var parcelas = parcelasDe(v0);
  var data = v0.data.isNotEmpty ? v0.data : hoje();
  String? cartao = v0.txt('cartao').isNotEmpty ? v0.txt('cartao') : cartoes.first.id;
  String? erro;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) {
        final v = numero(valor.text);
        return AlertDialog(
          title: Text(c == null ? 'Compra no cartão' : 'Editar compra'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nome,
                    autofocus: c == null,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'O que comprou'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valor,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Valor total', prefixText: 'R\$ '),
                    onChanged: (_) => mudar(() {}),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: parcelas,
                          decoration: const InputDecoration(labelText: 'Parcelas'),
                          items: [
                            for (var p = 1; p <= 24; p++)
                              DropdownMenuItem(value: p, child: Text(p == 1 ? 'À vista' : '${p}x')),
                          ],
                          onChanged: (x) => mudar(() => parcelas = x ?? 1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: dataDe(data),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (d != null) mudar(() => data = iso(d));
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'Data da compra'),
                            child: Text(diaMes(data)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (parcelas > 1 && v > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '$parcelas parcelas de ${reais(v / parcelas)}',
                        style: const TextStyle(color: Cores.apagado, fontSize: 12.5),
                      ),
                    ),
                  if (cartoes.length > 1) ...[
                    const SizedBox(height: 14),
                    const Text('Cartão', style: TextStyle(color: Cores.apagado, fontSize: 13)),
                    const SizedBox(height: 6),
                    EscolhaCartao(cartao, (x) => mudar(() => cartao = x)),
                  ],
                  if (erro != null) ...[
                    const SizedBox(height: 8),
                    Text(erro!, style: const TextStyle(color: Cores.vermelho)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (c != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'apagar'),
                child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (nome.text.trim().isEmpty || numero(valor.text) <= 0 || cartao == null) {
                  mudar(() => erro = 'Preencha o que comprou e o valor.');
                  return;
                }
                Navigator.pop(ctx, 'salvar');
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
  if (!context.mounted) return;
  if (r == 'apagar') {
    await apagarComDesfazer(context, c!.id);
  } else if (r == 'salvar') {
    final n = nome.text.trim();
    final d = {
      ...?c?.d,
      't': Tipo.compraCartao,
      'titulo': n[0].toUpperCase() + n.substring(1),
      'valor': numero(valor.text),
      'parcelas': parcelas,
      'data': data,
      'cartao': cartao,
    };
    final doCartao = Dados.i.pegar(cartao!);
    if (c == null && doCartao != null) {
      await lancarConferindo(context, doCartao, [(Dados.novoId(), d)]);
    } else {
      await Dados.i.salvar(c?.id, d);
    }
  }
}

/// Para a previsão de Meus gastos: faturas do mês ainda não pagas.
double faturasAPagar(String mes) => Dados.i
    .doTipo(Tipo.cartao)
    .where((c) => pagamentoFatura(c, mes) == null && !antesDoCadastro(c, mes))
    .fold(0, (s, c) => s + totalFatura(c, mes));

// ======================= Colar compras =======================
//
// Formato (uma por linha):
//   Fatura 2026-12
//   25/10/2026; Mercado Livre; 53,66; 6/9      ← valor da parcela e qual parcela
//   02/11/2026; Atacadão; 239,75               ← à vista
//   01/11/2026; Estorno Laroche; -68,26        ← estorno (negativo)

// Também aceita a lista do Nubank do jeito que ela vem: o CSV
// (date,title,amount) e o OFX. Ela é convertida para o formato acima.

/// Converte a lista do Nubank (CSV ou OFX). Outro texto volta como estava.
String converterNubank(String texto, Item cartao) {
  final linhas = <(DateTime, String, double)>[];
  if (texto.contains('<STMTTRN>')) {
    for (final b in RegExp(r'<STMTTRN>(.*?)(?=</STMTTRN>|<STMTTRN>|$)', dotAll: true).allMatches(texto)) {
      String campo(String k) => RegExp('<$k>([^<\\r\\n]*)').firstMatch(b.group(1)!)?.group(1)?.trim() ?? '';
      final d = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(campo('DTPOSTED'));
      final v = double.tryParse(campo('TRNAMT').replaceAll(',', '.'));
      if (d == null || v == null) continue;
      final nome = campo('MEMO').isNotEmpty ? campo('MEMO') : campo('NAME');
      // No OFX a compra é negativa.
      linhas.add((
        DateTime(int.parse(d.group(1)!), int.parse(d.group(2)!), int.parse(d.group(3)!)),
        nome.replaceAll('&amp;', '&'),
        -v,
      ));
    }
  } else {
    final comCategoria = RegExp(r'^\W*date\W+category\W', caseSensitive: false, multiLine: true).hasMatch(texto);
    final re = RegExp(
      r'^"?(\d{4})-(\d{2})-(\d{2})"?\s*[,;\t]\s*(.+?)\s*(?:,\s*"?(-?\d+(?:\.\d+)?)"?|[;\t]\s*"?(-?[\d.,]+)"?)$',
    );
    for (final bruta in texto.split('\n')) {
      final m = re.firstMatch(bruta.trim());
      if (m == null) continue;
      var nome = m.group(4)!;
      if (comCategoria) nome = nome.replaceFirst(RegExp(r'^[^,;\t]*[,;\t]\s*'), '');
      if (nome.length > 1 && nome.startsWith('"') && nome.endsWith('"')) {
        nome = nome.substring(1, nome.length - 1).replaceAll('""', '"');
      }
      linhas.add((
        DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!)),
        nome,
        m.group(5) != null ? double.parse(m.group(5)!) : numero(m.group(6)),
      ));
    }
  }
  // Pagamento da fatura não é compra.
  linhas.removeWhere((l) => l.$3 == 0 || (l.$3 < 0 && l.$2.toLowerCase().startsWith('pagamento recebido')));
  if (linhas.isEmpty) return texto;

  // O Nubank exporta uma fatura por vez: vale a do lançamento mais recente
  // (as parcelas vêm com a data da véspera). Período maior: cada uma pela data.
  final datas = linhas.map((l) => l.$1).toList()..sort();
  final umaSo = datas.last.difference(datas.first).inDays <= 35;
  final porFatura = <String, List<String>>{};
  for (final (data, nome, valor) in linhas) {
    final f = faturaDaData(cartao, umaSo ? datas.last : data);
    final abre = fechamentoFatura(cartao, _somarMes(f, -1));
    final d = data.isBefore(abre) ? abre : data;
    final p = RegExp(r'^(.*?)\s*-\s*Parcela\s+(\d+)\s*/\s*(\d+)$', caseSensitive: false).firstMatch(nome);
    final titulo = (p?.group(1) ?? nome).replaceAll(';', ' ').trim();
    String dois(int n) => n.toString().padLeft(2, '0');
    // A data da parcela fica como veio; é a fatura que diz onde ela cai.
    final dia = p != null ? data : d;
    (porFatura[f] ??= []).add(
      '${dois(dia.day)}/${dois(dia.month)}/${dia.year}; $titulo; ${valor.toStringAsFixed(2).replaceAll('.', ',')}'
      '${p != null ? '; ${p.group(2)}/${p.group(3)}' : ''}',
    );
  }
  return [
    for (final e in porFatura.entries) ...['Fatura ${e.key}', ...e.value],
  ].join('\n');
}

/// Abre o seletor do aparelho e devolve o texto do arquivo, ou null se desistiu.
Future<String?> _escolherArquivo() async {
  // Sem filtro de tipo: o Android não conhece .ofx e esconderia o arquivo.
  final f = await openFile();
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Lê o texto colado. Devolve as compras prontas para salvar (id fixo: colar de novo não duplica).
List<(String, Map<String, dynamic>)> lerCompras(String texto, Item cartao) {
  final r = <(String, Map<String, dynamic>)>[];
  final vistos = <String, int>{};
  String? fatura;
  for (final bruta in converterNubank(texto, cartao).split('\n')) {
    final l = bruta.trim();
    if (l.isEmpty) continue;
    final f = RegExp(r'^fatura\s+(\d{4})-(\d{2})', caseSensitive: false).firstMatch(l);
    if (f != null) {
      fatura = '${f.group(1)}-${f.group(2)}';
      continue;
    }
    final p = l.split(';').map((e) => e.trim()).toList();
    if (p.length < 3) continue;
    final dm = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(p[0]);
    if (dm == null) continue;
    var data = DateTime(int.parse(dm.group(3)!), int.parse(dm.group(2)!), int.parse(dm.group(1)!));
    final valor = numero(p[2]);
    if (valor == 0) continue;
    var parcela = 1, total = 1;
    if (p.length > 3) {
      final pm = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(p[3]);
      if (pm != null) {
        parcela = int.parse(pm.group(1)!);
        total = int.parse(pm.group(2)!);
      }
    }
    if (total > 1 && fatura != null) {
      // Parcela k na fatura F → a 1ª parcela foi na fatura F-(k-1).
      final primeira = _somarMes(fatura, -(parcela - 1));
      data = fechamentoFatura(cartao, primeira).subtract(const Duration(days: 1));
    }
    // Duas linhas iguais são duas compras: a segunda ganha outro id.
    final base = 'imp_${cartao.id}_${fatura ?? ''}_${l.hashCode & 0x7fffffff}';
    final vez = vistos[base] = (vistos[base] ?? 0) + 1;
    final id = vez == 1 ? base : '${base}_$vez';
    r.add((
      id,
      {
        't': Tipo.compraCartao,
        'titulo': p[1],
        'valor': double.parse((valor * total).toStringAsFixed(2)),
        'parcelas': total,
        'data': iso(data),
        'cartao': cartao.id,
      },
    ));
  }
  return r;
}

Future<void> colarCompras(BuildContext context) async {
  final cartoes = Dados.i.doTipo(Tipo.cartao);
  if (cartoes.isEmpty) return;
  final texto = TextEditingController();
  String? cartao = cartoes.first.id;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) {
        final c = cartoes.where((e) => e.id == cartao).firstOrNull ?? cartoes.first;
        final lidas = lerCompras(texto.text, c);
        final faturas = RegExp(
          r'^fatura\s+(\d{4}-\d{2})',
          caseSensitive: false,
          multiLine: true,
        ).allMatches(converterNubank(texto.text, c)).map((m) => m.group(1)!).toSet();
        final onde = faturas.length == 1 ? 'na fatura de ${nomeMes(dataDe('${faturas.first}-01'))}' : 'no total';
        final soma = lidas.fold<double>(0, (s, e) {
          final n = (e.$2['parcelas'] as int);
          return s + (e.$2['valor'] as double) / n;
        });
        return AlertDialog(
          title: const Text('Colar compras'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (cartoes.length > 1) ...[
                  EscolhaCartao(cartao, (x) => mudar(() => cartao = x)),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  onPressed: () async {
                    String? t;
                    try {
                      t = await _escolherArquivo();
                    } catch (_) {
                      if (ctx.mounted) aviso(ctx, 'Não consegui abrir esse arquivo.');
                    }
                    if (t == null || !ctx.mounted) return;
                    texto.text = t;
                    mudar(() {});
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Escolher arquivo do Nubank (OFX ou CSV)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: texto,
                  autofocus: true,
                  minLines: 8,
                  maxLines: 14,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'Ou cole aqui a lista de compras'),
                  onChanged: (_) => mudar(() {}),
                ),
                const SizedBox(height: 8),
                Text(
                  lidas.isEmpty
                      ? 'Nenhuma compra reconhecida ainda.'
                      : '${lidas.length} compras · ${reais(soma)} $onde',
                  style: const TextStyle(color: Cores.apagado),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: lidas.isEmpty ? null : () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        );
      },
    ),
  );
  if (ok != true) return;
  final c = cartoes.where((e) => e.id == cartao).firstOrNull ?? cartoes.first;
  final lidas = lerCompras(texto.text, c);
  if (!context.mounted) return;
  final entraram = await lancarConferindo(context, c, lidas);
  if (!context.mounted) return;
  aviso(
    context,
    entraram == null ? 'Nada foi lançado.' : '$entraram de ${lidas.length} compras lançadas no ${c.titulo}.',
  );
}

// ======================= Meio de pagamento =======================

/// "dinheiro", "debito" ou o id de um cartão.
bool ehCartao(String pagamento) => Dados.i.pegar(pagamento)?.tipo == Tipo.cartao;

String nomePagamento(String p) => switch (p) {
  'dinheiro' => 'Dinheiro',
  'debito' => 'Débito',
  _ => Dados.i.pegar(p)?.titulo ?? '—',
};

/// Botõezinhos: cartões, Dinheiro e Débito.
class EscolhaPagamento extends StatelessWidget {
  final String? atual;
  final ValueChanged<String> aoEscolher;
  const EscolhaPagamento(this.atual, this.aoEscolher, {super.key});
  @override
  Widget build(BuildContext context) {
    final opcoes = [...Dados.i.doTipo(Tipo.cartao).map((c) => c.id), 'dinheiro', 'debito'];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final o in opcoes)
          FilterChip(
            avatar: Icon(
              o == 'dinheiro'
                  ? Icons.payments_outlined
                  : (o == 'debito' ? Icons.account_balance_outlined : Icons.credit_card_rounded),
              size: 16,
              color: o == atual ? Cores.destaque : Cores.apagado,
            ),
            label: Text(nomePagamento(o), style: const TextStyle(fontSize: 13)),
            selected: o == atual,
            showCheckmark: false,
            selectedColor: Cores.destaque.withValues(alpha: 0.18),
            side: BorderSide(color: o == atual ? Cores.destaque : linhaFina, width: 0.8),
            shape: const StadiumBorder(),
            onSelected: (_) => aoEscolher(o),
          ),
      ],
    );
  }
}

/// Pergunta como pagou. Devolve "dinheiro", "debito", o id do cartão, ou null se cancelar.
Future<String?> perguntarPagamento(BuildContext context, String titulo) {
  final opcoes = [...Dados.i.doTipo(Tipo.cartao).map((c) => c.id), 'dinheiro', 'debito'];
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(titulo),
      children: [
        for (final o in opcoes)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, o),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    o == 'dinheiro'
                        ? Icons.payments_outlined
                        : (o == 'debito' ? Icons.account_balance_outlined : Icons.credit_card_rounded),
                    color: Cores.destaque,
                  ),
                  const SizedBox(width: 12),
                  Text(nomePagamento(o), style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
