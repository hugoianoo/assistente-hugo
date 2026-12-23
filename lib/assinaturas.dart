import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'cartao.dart';
import 'comum.dart';
import 'dados.dart';
import 'tema.dart';

/// Tipos de assinatura (marcados em botõezinhos).
const tiposAssinatura = ['Trabalho', 'Filmes e séries', 'Pessoal'];

bool _anual(Item s) => s.txt('periodo') == 'anual';
int _dia(Item s) => (numero(s.d['dia']).toInt()).clamp(1, 31);
int _mes(Item s) => (numero(s.d['mes']).toInt()).clamp(1, 12);

/// Quanto a assinatura pesa por mês (anual entra dividida por 12).
double porMes(Item s) => _anual(s) ? s.valor('valor') / 12 : s.valor('valor');

/// Quanto custa no ano.
double porAno(Item s) => _anual(s) ? s.valor('valor') : s.valor('valor') * 12;

DateTime _noMes(int ano, int mes, int dia) {
  final ultimo = DateTime(ano, mes + 1, 0).day; // dia 31 em fevereiro → 28/29
  return DateTime(ano, mes, dia > ultimo ? ultimo : dia);
}

/// Datas de cobrança entre [de] e [ate] (os dois dias contam).
List<DateTime> cobrancasEntre(Item s, DateTime de, DateTime ate) {
  final r = <DateTime>[];
  final a = DateTime(de.year, de.month, de.day), b = DateTime(ate.year, ate.month, ate.day);
  if (b.isBefore(a)) return r;
  if (_anual(s)) {
    for (var ano = a.year; ano <= b.year; ano++) {
      final d = _noMes(ano, _mes(s), _dia(s));
      if (!d.isBefore(a) && !d.isAfter(b)) r.add(d);
    }
  } else {
    var ano = a.year, mes = a.month;
    while (DateTime(ano, mes).compareTo(DateTime(b.year, b.month)) <= 0) {
      final d = _noMes(ano, mes, _dia(s));
      if (!d.isBefore(a) && !d.isAfter(b)) r.add(d);
      mes++;
      if (mes > 12) {
        mes = 1;
        ano++;
      }
    }
  }
  return r;
}

/// Próxima cobrança a partir de hoje (hoje conta).
DateTime proximaCobranca(Item s, [DateTime? agora]) {
  final h = agora ?? DateTime.now();
  final c = cobrancasEntre(s, h, DateTime(h.year + 1, h.month, h.day));
  return c.isEmpty ? DateTime(h.year + 1, h.month, h.day) : c.first;
}

String _quando(Item s) => _anual(s)
    ? 'Todo ano em ${_dia(s).toString().padLeft(2, '0')}/${_mes(s).toString().padLeft(2, '0')}'
    : 'Todo dia ${_dia(s)}';

// ======================= Lançar nos gastos =======================

/// No dia da cobrança, o valor vai sozinho para os gastos:
/// Todas vão para Meus gastos (categoria Assinaturas).
class Cobrancas {
  static Timer? _espera;
  static bool _ligado = false;

  static void iniciar() {
    if (_ligado) return;
    _ligado = true;
    Dados.i.addListener(_mudou);
    // Confere de hora em hora (para o app aberto passar da meia-noite).
    Timer.periodic(const Duration(hours: 1), (_) => _mudou());
    _mudou();
  }

  static void _mudou() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 3), lancar);
  }

  static Future<void> lancar() async {
    if (Dados.i.carregando) return;
    // Gastos recorrentes antigos sem data de início: começam neste mês.
    // Tarefa de entrega de um trabalho que foi apagado: sai também.
    for (final t in Dados.i.doTipo(Tipo.tarefa).where((t) => t.id.startsWith('entrega_'))) {
      if (Dados.i.pegar(t.txt('trabalho')) == null) await Dados.i.apagar(t.id);
    }
    for (final c in Dados.i.doTipo(Tipo.conta).where((c) => c.txt('desde').isEmpty)) {
      await Dados.i.salvar(c.id, {...c.d, 'desde': hoje()});
    }
    // Assinatura paga no cartão: fica só na fatura, nunca em Meus gastos.
    // Paga em dinheiro ou débito: entra em Meus gastos (categoria Assinaturas)
    // logo no começo do mês, com a data de cada cobrança. Nenhuma vai para o
    // Financeiro do trabalho. Conta desde o dia 1º do mês do cadastro.
    final h = hoje();
    final hojeD = dataDe(h);
    final fimDoMes = DateTime(hojeD.year, hojeD.month + 1, 0);
    final lancadas = [
      ...Dados.i.doTipo(Tipo.gastoPessoal),
      ...Dados.i.doTipo(Tipo.gastoTrabalho),
    ].where((g) => g.id.startsWith('assin_')).toList();
    final assinaturas = Dados.i.doTipo(Tipo.assinatura).where((s) => !ehCartao(s.txt('cartao')));
    final noCartao = Dados.i.doTipo(Tipo.assinatura).where((s) => ehCartao(s.txt('cartao'))).map((s) => s.id).toSet();
    final certas = <String>{};
    for (final s in assinaturas) {
      final desde = s.txt('desde').isNotEmpty ? dataDe(s.txt('desde')) : hojeD;
      for (final d in cobrancasEntre(s, DateTime(desde.year, desde.month), fimDoMes)) {
        // id fixo: se dois aparelhos lançarem ao mesmo tempo, fica um só.
        final id = 'assin_${s.id}_${iso(d)}';
        certas.add(id);
        final novo = {
          't': Tipo.gastoPessoal,
          'desc': 'Assinatura: ${s.titulo}',
          'cat': 'Assinaturas',
          'valor': s.valor('valor'),
          'data': iso(d),
        };
        final atual = Dados.i.pegar(id);
        // Cobranças passadas ficam como estão (a não ser que estejam no trabalho).
        final passada = iso(d).compareTo(h) < 0;
        if (atual == null ||
            atual.tipo != Tipo.gastoPessoal ||
            (!passada && (atual.valor('valor') != s.valor('valor') || atual.titulo != novo['desc']))) {
          await Dados.i.salvar(id, novo);
        }
      }
    }
    // Assinatura apagada ou mudada: tira as cobranças de hoje em diante que não valem mais.
    for (final g in lancadas) {
      if (certas.contains(g.id)) continue;
      final doCartao = noCartao.any((id) => g.id.startsWith('assin_${id}_'));
      if (doCartao || g.tipo == Tipo.gastoTrabalho || g.data.compareTo(h) >= 0) await Dados.i.apagar(g.id);
    }
  }
}

// ======================= Tela =======================

EdgeInsets _pad(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  final h = w < 600 ? 16.0 : 40.0;
  return EdgeInsets.fromLTRB(h, 12, h, 100);
}

class TelaAssinaturas extends StatelessWidget {
  const TelaAssinaturas({super.key});

  @override
  Widget build(BuildContext context) {
    final todas = Dados.i.doTipo(Tipo.assinatura)..sort((a, b) => proximaCobranca(a).compareTo(proximaCobranca(b)));
    final total = todas.fold<double>(0, (s, e) => s + porMes(e));
    final proxima = todas.isEmpty ? null : todas.first;
    final porTipo = <String, List<Item>>{};
    for (final s in todas) {
      final c = tiposAssinatura.contains(s.txt('cat')) ? s.txt('cat') : 'Pessoal';
      porTipo.putIfAbsent(c, () => []).add(s);
    }

    return ListView(
      padding: _pad(context),
      children: [
        Cabecalho('Assinaturas', acoes: [Botao('+ Assinatura', () => editarAssinatura(context))]),
        Grade([
          Numero('Total por mês (todas)', Valor(total, Cores.vermelho, tamanho: 22)),
          Numero('Total por ano', Valor(total * 12, Cores.vermelho, tamanho: 22)),
          Numero(
            'Próxima cobrança',
            Text(
              proxima == null ? '—' : '${_rotulo(proximaCobranca(proxima))} · ${proxima.titulo}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
        if (todas.isEmpty) ...[const SizedBox(height: 16), const Vazio('Nenhuma assinatura ainda.')],
        for (final t in tiposAssinatura)
          if (porTipo[t] != null) ...[
            Subtitulo(
              t,
              acoes: [
                Text(
                  '${reais(porTipo[t]!.fold<double>(0, (s, e) => s + porMes(e)))} /mês',
                  style: const TextStyle(color: Cores.apagado),
                ),
              ],
            ),
            for (final s in porTipo[t]!) _LinhaAssinatura(s),
          ],
      ],
    );
  }
}

String _rotulo(DateTime d) {
  final h = dataDe(hoje());
  final dif = d.difference(h).inDays;
  if (dif == 0) return 'Hoje';
  if (dif == 1) return 'Amanhã';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

class _LinhaAssinatura extends StatelessWidget {
  final Item s;
  const _LinhaAssinatura(this.s);
  @override
  Widget build(BuildContext context) {
    final p = proximaCobranca(s);
    final dif = p.difference(dataDe(hoje())).inDays;
    final perto = dif <= 1;
    return Linha(
      esquerda: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(12)),
        child: Icon(
          switch (s.txt('cat')) {
            'Trabalho' => Icons.work_outline_rounded,
            'Filmes e séries' => Icons.movie_outlined,
            _ => Icons.person_outline_rounded,
          },
          size: 20,
          color: Cores.apagado,
        ),
      ),
      titulo: s.titulo,
      sub: '${_quando(s)} · ${perto ? 'cobra ${_rotulo(p).toLowerCase()}' : 'próxima ${_rotulo(p)}'}',
      direita: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Valor(s.valor('valor'), perto ? Cores.amarelo : Cores.texto),
          Text(_anual(s) ? 'por ano' : 'por mês', style: const TextStyle(fontSize: 12, color: Cores.apagado)),
        ],
      ),
      onTap: () => _detalhes(context, s),
    );
  }
}

Future<void> _detalhes(BuildContext context, Item s) async {
  Widget linha(String a, String b, {Color? cor}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(a, style: const TextStyle(color: Cores.apagado)),
        ),
        Text(
          b,
          style: TextStyle(fontWeight: FontWeight.w600, color: cor),
        ),
      ],
    ),
  );
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.titulo),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            linha('Valor', '${reais(s.valor('valor'))} ${_anual(s) ? 'por ano' : 'por mês'}'),
            linha('Cobrança', _quando(s)),
            linha('Próxima cobrança', _rotulo(proximaCobranca(s))),
            linha('Tipo', s.txt('cat').isEmpty ? 'Pessoal' : s.txt('cat')),
            linha('Paga com', s.txt('cartao').isEmpty ? 'Dinheiro' : nomePagamento(s.txt('cartao'))),
            linha('Vai para', ehCartao(s.txt('cartao')) ? 'Fatura do cartão' : 'Meus gastos'),
            Divider(color: linhaFina, height: 24),
            linha('Total no ano', reais(porAno(s)), cor: Cores.vermelho),
            if (_anual(s)) linha('Equivale por mês', reais(porMes(s))),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'apagar'),
          child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx, 'editar'), child: const Text('Editar')),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
      ],
    ),
  );
  if (!context.mounted) return;
  if (r == 'apagar') {
    await apagarComDesfazer(context, s.id);
  } else if (r == 'editar') {
    await editarAssinatura(context, s);
  }
}

/// Formulário de assinatura (criar ou editar).
/// [ini]: campos já preenchidos (vindos da voz) de uma assinatura nova.
Future<void> editarAssinatura(BuildContext context, [Item? s, Map<String, dynamic>? ini]) async {
  final v0 = s ?? Item('', ini ?? const {});
  final nome = TextEditingController(text: v0.titulo);
  final valor = TextEditingController(
    text: v0.valor('valor') > 0 ? v0.valor('valor').toStringAsFixed(2).replaceAll('.', ',') : '',
  );
  var cat = tiposAssinatura.contains(v0.txt('cat')) ? v0.txt('cat') : 'Pessoal';
  var anual = _anual(v0);
  var dia = s != null || v0.d['dia'] != null ? _dia(v0) : DateTime.now().day;
  var mes = v0.d['mes'] != null ? _mes(v0) : DateTime.now().month;
  // Meio de pagamento: id do cartão, "dinheiro" ou "debito".
  final cartoes = Dados.i.doTipo(Tipo.cartao);
  var pagamento = s?.txt('cartao').isNotEmpty == true
      ? s!.txt('cartao')
      : (s == null && cartoes.isNotEmpty ? cartoes.first.id : 'dinheiro');
  String? erro;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: Text(s == null ? 'Nova assinatura' : 'Editar assinatura'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nome,
                  autofocus: s == null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nome (ex.: Netflix, Adobe)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: valor,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Valor', prefixText: 'R\$ '),
                ),
                const SizedBox(height: 16),
                const Text('Cobrança', style: TextStyle(color: Cores.apagado, fontSize: 13)),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Mensal')),
                    ButtonSegment(value: true, label: Text('Anual')),
                  ],
                  selected: {anual},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => mudar(() => anual = v.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: dia,
                        decoration: const InputDecoration(labelText: 'Dia da cobrança'),
                        items: [for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                        onChanged: (v) => mudar(() => dia = v ?? dia),
                      ),
                    ),
                    if (anual) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: mes,
                          decoration: const InputDecoration(labelText: 'Mês'),
                          items: [
                            for (var m = 1; m <= 12; m++)
                              DropdownMenuItem(value: m, child: Text(maiuscula(meses[m - 1]))),
                          ],
                          onChanged: (v) => mudar(() => mes = v ?? mes),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Como paga?', style: TextStyle(color: Cores.apagado, fontSize: 13)),
                const SizedBox(height: 6),
                EscolhaPagamento(pagamento, (x) => mudar(() => pagamento = x)),
                const SizedBox(height: 16),
                const Text('Tipo', style: TextStyle(color: Cores.apagado, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in tiposAssinatura)
                      FilterChip(
                        label: Text(t, style: const TextStyle(fontSize: 13)),
                        selected: t == cat,
                        checkmarkColor: Cores.destaque,
                        selectedColor: Cores.destaque.withValues(alpha: 0.18),
                        side: BorderSide(color: t == cat ? Cores.destaque : linhaFina, width: 0.8),
                        shape: const StadiumBorder(),
                        onSelected: (_) => mudar(() => cat = t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  ehCartao(pagamento)
                      ? 'Entra só na fatura do ${nomePagamento(pagamento)}. Não aparece em Meus gastos.'
                      : 'O valor entra sozinho em Meus gastos, na categoria Assinaturas, todo mês.',
                  style: const TextStyle(color: Cores.apagado, fontSize: 12.5),
                ),
                if (erro != null) ...[
                  const SizedBox(height: 8),
                  Text(erro!, style: const TextStyle(color: Cores.vermelho)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (nome.text.trim().isEmpty || numero(valor.text) <= 0) {
                mudar(() => erro = 'Preencha o nome e o valor.');
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final n = nome.text.trim();
  await Dados.i.salvar(s?.id, {
    ...?s?.d,
    't': Tipo.assinatura,
    'titulo': n[0].toUpperCase() + n.substring(1),
    'valor': numero(valor.text),
    'periodo': anual ? 'anual' : 'mensal',
    'dia': dia,
    'mes': mes,
    'cat': cat,
    'desde': s?.txt('desde').isNotEmpty == true ? s!.txt('desde') : hoje(),
    'cartao': pagamento,
  });
}
