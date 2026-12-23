import 'package:material_ui/material_ui.dart';

import 'assinaturas.dart';
import 'cartao.dart';
import 'comum.dart';
import 'dados.dart';
import 'tema.dart';
import 'telas.dart' show nav;

/// Contas que se repetem todo mês (aluguel, luz, água, internet…).
/// Cadastra com um valor médio; no "Paguei" coloca o valor exato,
/// que vai para Meus gastos.

/// A conta só vale a partir do mês em que foi cadastrada.
bool contaValeNoMes(Item c, String mes) {
  final desde = c.txt('desde').isNotEmpty ? c.txt('desde').substring(0, 7) : mesDe(DateTime.now());
  return mes.compareTo(desde) >= 0;
}

int diaDaConta(Item c) => (numero(c.d['dia']).toInt()).clamp(1, 31);

/// Data de vencimento da conta no mês "aaaa-mm".
DateTime vencimentoNoMes(Item c, String mes) {
  final a = int.parse(mes.substring(0, 4)), m = int.parse(mes.substring(5, 7));
  final ultimo = DateTime(a, m + 1, 0).day;
  final d = diaDaConta(c);
  return DateTime(a, m, d > ultimo ? ultimo : d);
}

/// O pagamento da conta naquele mês (ou null se ainda não pagou).
Item? pagamentoNoMes(Item c, String mes) =>
    Dados.i.doTipo(Tipo.gastoPessoal).where((g) => g.txt('conta') == c.id && g.data.startsWith(mes)).firstOrNull;

/// Aba "Gastos recorrentes".
class TelaRecorrentes extends StatelessWidget {
  const TelaRecorrentes({super.key});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = w < 600 ? 16.0 : 40.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(h, 12, h, 100),
      children: [
        Cabecalho(
          'Gastos recorrentes',
          acoes: [
            Paginador(nomeMes(nav.mes), () => nav.mudarMes(-1), () => nav.mudarMes(1)),
            Botao('+ Recorrente', () => editarConta(context)),
          ],
        ),
        SecaoContas(mesDe(nav.mes)),
      ],
    );
  }
}

class SecaoContas extends StatelessWidget {
  final String mes; // "aaaa-mm"
  const SecaoContas(this.mes, {super.key});

  @override
  Widget build(BuildContext context) {
    final contas = Dados.i.doTipo(Tipo.conta).where((c) => contaValeNoMes(c, mes)).toList()
      ..sort((a, b) => diaDaConta(a).compareTo(diaDaConta(b)));
    final media = contas.fold<double>(0, (s, c) => s + c.valor('valor'));
    final falta = contas.where((c) => pagamentoNoMes(c, mes) == null).fold<double>(0, (s, c) => s + c.valor('valor'));
    final hojeD = dataDe(hoje());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (contas.isEmpty)
          const Vazio('Cadastre aqui os gastos de todo mês: aluguel, luz, água, internet…')
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 18,
              runSpacing: 4,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Média por mês  ',
                        style: TextStyle(color: Cores.apagado),
                      ),
                      TextSpan(
                        text: reais(media),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Falta pagar  ',
                        style: TextStyle(color: Cores.apagado),
                      ),
                      TextSpan(
                        text: reais(falta),
                        style: TextStyle(fontWeight: FontWeight.w600, color: falta > 0 ? Cores.amarelo : Cores.verde),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final c in contas) _LinhaConta(c, mes, hojeD),
        ],
      ],
    );
  }
}

class _LinhaConta extends StatelessWidget {
  final Item c;
  final String mes;
  final DateTime hojeD;
  const _LinhaConta(this.c, this.mes, this.hojeD);

  @override
  Widget build(BuildContext context) {
    final pago = pagamentoNoMes(c, mes);
    final venc = vencimentoNoMes(c, mes);
    final dif = venc.difference(hojeD).inDays;
    String sub;
    Color? cor;
    if (pago != null) {
      sub = 'Paga em ${diaMes(pago.data)} · ${reais(pago.valor('valor'))}';
    } else if (dif < 0) {
      sub = 'Atrasada · venceu dia ${venc.day}';
      cor = Cores.vermelho;
    } else if (dif <= 1) {
      sub = dif == 0 ? 'Vence hoje' : 'Vence amanhã';
      cor = Cores.amarelo;
    } else {
      sub = 'Vence dia ${venc.day} · média ${reais(c.valor('valor'))}';
    }
    return Linha(
      esquerda: Hora('dia ${diaDaConta(c)}'),
      titulo: c.titulo,
      sub: cor == null ? sub : null,
      onTap: () => editarConta(context, c),
      direita: pago != null
          ? const Icon(Icons.check_circle_rounded, color: Cores.verde)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cor != null) ...[
                  Text(
                    sub,
                    style: TextStyle(color: cor, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 10),
                ],
                FilledButton.tonal(
                  onPressed: () => _paguei(context, c, mes),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Paguei'),
                ),
              ],
            ),
    );
  }
}

Future<void> _paguei(BuildContext context, Item c, String mes) async {
  final valor = TextEditingController(text: c.valor('valor').toStringAsFixed(2).replaceAll('.', ','));
  final v = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(c.titulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Quanto veio a conta?', style: TextStyle(color: Cores.apagado)),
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
  // Pagando no mês de hoje: data de hoje. Mês passado/futuro: data do vencimento.
  final data = hoje().startsWith(mes) ? hoje() : iso(vencimentoNoMes(c, mes));
  await Dados.i.salvar(null, {
    't': Tipo.gastoPessoal,
    'desc': c.titulo,
    'cat': c.txt('cat').isNotEmpty ? c.txt('cat') : 'Contas da casa',
    'valor': v,
    'data': data,
    'conta': c.id,
  });
  if (context.mounted) aviso(context, '${c.titulo}: ${reais(v)} foi para Meus gastos.');
}

/// Cadastrar ou editar uma conta recorrente.
/// [ini]: campos já preenchidos (vindos da voz) de um gasto novo.
Future<void> editarConta(BuildContext context, [Item? c, Map<String, dynamic>? ini]) async {
  final v0 = c ?? Item('', ini ?? const {});
  final nome = TextEditingController(text: v0.titulo);
  final valor = TextEditingController(
    text: v0.valor('valor') > 0 ? v0.valor('valor').toStringAsFixed(2).replaceAll('.', ',') : '',
  );
  var dia = c != null || v0.d['dia'] != null ? diaDaConta(v0) : 10;
  String? erro;

  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: Text(c == null ? 'Novo gasto recorrente' : 'Editar gasto recorrente'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nome,
                autofocus: c == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Conta (ex.: aluguel, luz, internet)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: valor,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor médio', prefixText: 'R\$ '),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: dia,
                decoration: const InputDecoration(labelText: 'Dia do vencimento'),
                items: [for (var d = 1; d <= 31; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                onChanged: (v) => mudar(() => dia = v ?? dia),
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
                mudar(() => erro = 'Coloque o nome da conta.');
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
      't': Tipo.conta,
      'titulo': n[0].toUpperCase() + n.substring(1),
      'valor': numero(valor.text),
      'dia': dia,
      'cat': 'Contas da casa',
      'desde': c?.txt('desde').isNotEmpty == true ? c!.txt('desde') : hoje(),
    });
  }
}

/// O que ainda vai sair em Meus gastos no mês "aaaa-mm", por categoria:
/// assinaturas (menos as de Trabalho) ainda não cobradas e
/// gastos recorrentes ainda não pagos (pela média).
Map<String, double> previstoAPagar(String mes) {
  final r = <String, double>{};
  final a = int.parse(mes.substring(0, 4)), m = int.parse(mes.substring(5, 7));
  final inicio = DateTime(a, m), fim = DateTime(a, m + 1, 0);
  final hojeD = dataDe(hoje());
  // Assinaturas do mês atual já entram em Meus gastos no começo do mês;
  // aqui só os meses que ainda não começaram.
  if (inicio.isAfter(hojeD)) {
    for (final s in Dados.i.doTipo(Tipo.assinatura).where((s) => !ehCartao(s.txt('cartao')))) {
      for (final _ in cobrancasEntre(s, inicio, fim)) {
        r['Assinaturas'] = (r['Assinaturas'] ?? 0) + s.valor('valor');
      }
    }
  }
  // Faturas do cartão que vencem no mês e ainda não foram pagas.
  final fat = faturasAPagar(mes);
  if (fat > 0) r['Cartão de crédito'] = fat;
  for (final c in Dados.i.doTipo(Tipo.conta)) {
    if (!contaValeNoMes(c, mes) || pagamentoNoMes(c, mes) != null) continue;
    final cat = c.txt('cat').isNotEmpty ? c.txt('cat') : 'Contas da casa';
    r[cat] = (r[cat] ?? 0) + c.valor('valor');
  }
  return r;
}
