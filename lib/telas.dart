import 'package:material_ui/material_ui.dart';

import 'comum.dart';
import 'contas.dart';
import 'dados.dart';
import 'formularios.dart';
import 'mapas.dart';
import 'tema.dart';

/// Estado de navegação compartilhado: mês, semana e dia selecionados.
class Navegacao extends ChangeNotifier {
  DateTime mes = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime semana = segunda(DateTime.now());
  String dia = hoje();

  void mudarMes(int d) {
    mes = DateTime(mes.year, mes.month + d);
    notifyListeners();
  }

  void mudarSemana(int d) {
    semana = DateTime(semana.year, semana.month, semana.day + 7 * d);
    notifyListeners();
  }

  void irPara(String data) {
    final d = dataDe(data);
    dia = data;
    mes = DateTime(d.year, d.month);
    semana = segunda(d);
    notifyListeners();
  }
}

final nav = Navegacao();

String rotuloSemana(DateTime s) {
  final e = DateTime(s.year, s.month, s.day + 6);
  String f(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  return '${f(s)} a ${f(e)}';
}

/// "8/12 22:00 → 9/12 17:00"
String _periodo(Item e) {
  final a = dataDe(e.data), b = dataDe(e.dataFim);
  final ha = e.hora, hb = e.txt('fim');
  return '${a.day}/${a.month}${ha.isNotEmpty ? ' $ha' : ''} → ${b.day}/${b.month}${hb.isNotEmpty ? ' $hb' : ''}';
}

List<Item> itensDoDia(String d) {
  final l = [
    ...Dados.i.doTipo(Tipo.compromisso).where((e) => e.ocupa(d)),
    ...Dados.i.doTipo(Tipo.trabalho).where((e) => e.ocupa(d)),
  ];
  l.sort((a, b) => (a.hora.isEmpty ? '99' : a.hora).compareTo(b.hora.isEmpty ? '99' : b.hora));
  return l;
}

void abrirItem(BuildContext context, Item i) {
  if (i.tipo == Tipo.trabalho) {
    detalheTrabalho(context, i.id);
  } else {
    editar(context, i.tipo, id: i.id);
  }
}

// ======================= 1. Agenda do mês =======================
class TelaAgenda extends StatelessWidget {
  const TelaAgenda({super.key});
  @override
  Widget build(BuildContext context) {
    final m = nav.mes;
    final primeiro = DateTime(m.year, m.month, 1);
    final inicio = primeiro.subtract(Duration(days: primeiro.weekday - 1));
    final ultimo = DateTime(m.year, m.month + 1, 0);
    final semanas = ((ultimo.difference(inicio).inDays + 1) / 7).ceil();
    final estreito = MediaQuery.sizeOf(context).width < 600;
    final sd = dataDe(nav.dia);
    final lista = itensDoDia(nav.dia);

    return ListView(
      padding: _pad(context),
      children: [
        Cabecalho(
          'Agenda do mês',
          acoes: [
            Paginador(nomeMes(m), () => nav.mudarMes(-1), () => nav.mudarMes(1)),
            Botao('+ Compromisso', () => editar(context, Tipo.compromisso, iniciais: {'data': nav.dia})),
          ],
        ),
        Row(
          children: [
            for (final d in diasCurtos)
              Expanded(
                child: Center(
                  child: Text(d, style: const TextStyle(fontSize: 13, color: Cores.apagado)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var w = 0; w < semanas; w++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var k = 0; k < 7; k++)
                  Expanded(child: _Dia(DateTime(inicio.year, inicio.month, inicio.day + w * 7 + k), estreito)),
              ],
            ),
          ),
        Subtitulo('${maiuscula(diasLongos[sd.weekday - 1])}, ${sd.day} de ${meses[sd.month - 1]}'),
        if (lista.isEmpty) const Vazio('Nada marcado neste dia.'),
        for (final e in lista)
          Linha(
            // em dias do meio de um evento longo, a hora de início não vale: mostra "dia todo"
            esquerda: Hora(
              e.data == nav.dia
                  ? e.hora
                  : (e.dataFim == nav.dia && e.txt('fim').isNotEmpty ? '–${e.txt('fim')}' : 'todo'),
            ),
            titulo: e.titulo,
            sub: [
              if (e.tipo == Tipo.trabalho) 'Trabalho',
              if (e.dataFim != e.data) _periodo(e),
              if (e.tipo == Tipo.trabalho && e.txt('local').isNotEmpty) e.txt('local'),
              if (Dados.i.choque(e).$1 > 0) textoChoque(Dados.i.choque(e).$2),
            ].join(' · '),
            direita: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AlertaChoque(Dados.i.choque(e).$1),
                if (e.tipo == Tipo.trabalho) ...[const SizedBox(width: 8), const _EtiquetaTrabalho()],
              ],
            ),
            onTap: () => abrirItem(context, e),
          ),
      ],
    );
  }
}

class _Dia extends StatelessWidget {
  final DateTime d;
  final bool estreito;
  const _Dia(this.d, this.estreito);
  @override
  Widget build(BuildContext context) {
    final ds = iso(d);
    final its = itensDoDia(ds);
    final fora = d.month != nav.mes.month;
    final ehHoje = ds == hoje();
    final sel = ds == nav.dia;
    final choque = Dados.i.choqueDoDia(its);
    return Opacity(
      opacity: fora ? .35 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: Cores.cartao,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: sel
                  ? Cores.destaque
                  : (choque > 0 ? corDoChoque(choque).withValues(alpha: 0.7) : Colors.transparent),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => nav.irPara(ds),
            child: SizedBox(
              height: estreito ? 58 : 104,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: ehHoje ? Cores.destaque : null, shape: BoxShape.circle),
                          child: Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ehHoje ? Cores.lateral : null,
                            ),
                          ),
                        ),
                        const Spacer(),
                        AlertaChoque(choque, tamanho: estreito ? 13 : 16),
                      ],
                    ),
                    const SizedBox(height: 3),
                    if (estreito)
                      Wrap(
                        spacing: 3,
                        runSpacing: 3,
                        children: [
                          for (final e in its.take(4))
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: e.tipo == Tipo.trabalho ? Cores.trabalho : Cores.apagado,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      )
                    else ...[
                      for (final e in its.take(3))
                        _Chip('${e.hora.isNotEmpty ? '${e.hora} ' : ''}${e.titulo}', e.tipo == Tipo.trabalho),
                      if (its.length > 3)
                        Text('+${its.length - 3}', style: const TextStyle(fontSize: 12, color: Cores.apagado)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String t;
  final bool trabalho;
  const _Chip(this.t, this.trabalho);
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 3),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    width: double.infinity,
    decoration: BoxDecoration(
      color: trabalho ? Cores.trabalho.withValues(alpha: .22) : Cores.cartao2,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: trabalho ? const Color(0xFFCFE1F7) : null),
    ),
  );
}

class _EtiquetaTrabalho extends StatelessWidget {
  const _EtiquetaTrabalho();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: Cores.trabalho.withValues(alpha: .22), borderRadius: BorderRadius.circular(6)),
    child: const Text('foto/vídeo', style: TextStyle(fontSize: 12, color: Color(0xFFCFE1F7))),
  );
}

// ======================= 2. Tarefas =======================

/// O dia da tarefa na lista: o da entrega ou, sem data, o dia em que foi adicionada.
/// (Uma sem data que foi posta numa semana mais para frente vale a partir dela.)
String diaDaTarefa(Item t) {
  if (t.data.isNotEmpty) return t.data;
  final ms = numero(t.d['criado']).toInt();
  final criada = ms > 0 ? iso(DateTime.fromMillisecondsSinceEpoch(ms)) : '';
  final semana = t.txt('semana');
  if (semana.compareTo(criada) > 0) return semana;
  return criada.isNotEmpty ? criada : hoje();
}

/// Todas as tarefas numa lista só, na ordem dos dias, separadas por semana.
/// A feita fica no lugar dela (riscada). As feitas de semanas que já passaram
/// vêm à parte, para a lista não começar com tarefa velha resolvida.
({List<List<Item>> semanas, List<Item> antigasFeitas}) listaDeTarefas(Iterable<Item> tarefas, {DateTime? agora}) {
  final estaSemana = iso(segunda(agora ?? DateTime.now()));
  final dias = {for (final t in tarefas) t.id: diaDaTarefa(t)};
  int ordem(Item a, Item b) {
    var c = dias[a.id]!.compareTo(dias[b.id]!);
    if (c == 0) c = (a.hora.isEmpty ? '99' : a.hora).compareTo(b.hora.isEmpty ? '99' : b.hora);
    return c != 0 ? c : numero(a.d['criado']).compareTo(numero(b.d['criado']));
  }

  final antigas = <Item>[];
  final porSemana = <String, List<Item>>{};
  for (final t in tarefas.toList()..sort(ordem)) {
    final s = iso(segunda(dataDe(dias[t.id]!)));
    if (t.feita && s.compareTo(estaSemana) < 0) {
      antigas.add(t);
    } else {
      (porSemana[s] ??= []).add(t);
    }
  }
  return (semanas: porSemana.values.toList(), antigasFeitas: antigas);
}

/// "sex 18/12 · 19:00", ou vazio se a tarefa não tem data.
String quandoDaTarefa(Item t) {
  if (t.data.isEmpty) return t.hora;
  final dia = '${diasCurtos[dataDe(t.data).weekday - 1]} ${diaMes(t.data)}';
  return t.hora.isEmpty ? dia : '$dia · ${t.hora}';
}

class TelaTarefas extends StatefulWidget {
  const TelaTarefas({super.key});
  @override
  State<TelaTarefas> createState() => _TelaTarefasState();
}

class _TelaTarefasState extends State<TelaTarefas> {
  final _c = TextEditingController();
  final _foco = FocusNode();
  bool _verAntigas = false;

  @override
  void dispose() {
    _c.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _adicionar() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    Dados.i.salvar(null, {
      't': Tipo.tarefa,
      'titulo': t,
      'feita': false,
      'semana': iso(segunda(DateTime.now())),
      'criado': DateTime.now().millisecondsSinceEpoch,
    });
    _c.clear();
    _foco.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final lista = listaDeTarefas(Dados.i.doTipo(Tipo.tarefa));
    final antigas = lista.antigasFeitas;
    return ListView(
      padding: _pad(context),
      children: [
        const Cabecalho('Tarefas'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _c,
                focusNode: _foco,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Nova tarefa (ex.: lavar roupa)'),
                onSubmitted: (_) => _adicionar(),
              ),
            ),
            const SizedBox(width: 8),
            Botao('Adicionar', _adicionar),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Tarefa com horário',
              icon: const Icon(Icons.alarm_add, color: Cores.destaque),
              onPressed: () {
                final t = _c.text.trim();
                _c.clear();
                editar(context, Tipo.tarefa, iniciais: {'titulo': t});
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (antigas.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _verAntigas = !_verAntigas),
              child: Text(
                _verAntigas ? 'Esconder feitas antigas' : 'Ver feitas de semanas passadas (${antigas.length})',
                style: const TextStyle(color: Cores.apagado, fontSize: 13),
              ),
            ),
          ),
        if (_verAntigas && antigas.isNotEmpty) ...[for (final t in antigas) _linha(t), const SizedBox(height: 24)],
        if (lista.semanas.isEmpty) const Vazio('Nenhuma tarefa.'),
        // Uma lista só: entre uma semana e outra, apenas um espaço maior.
        for (final (i, semana) in lista.semanas.indexed) ...[
          if (i > 0) const SizedBox(height: 24),
          for (final t in semana) _linha(t),
        ],
      ],
    );
  }

  Widget _linha(Item t) {
    final quando = quandoDaTarefa(t);
    return Linha(
      key: ValueKey(t.id),
      esquerda: SizedBox(
        width: 28,
        child: Checkbox(value: t.feita, onChanged: (v) => Dados.i.salvar(t.id, {...t.d, 'feita': v ?? false})),
      ),
      titulo: t.titulo,
      riscado: t.feita,
      sub: quando.isEmpty ? null : '${t.hora.isEmpty ? '' : '⏰ '}$quando',
      onTap: () => editar(context, Tipo.tarefa, id: t.id),
      direita: IconButton(
        tooltip: 'Apagar',
        icon: const Icon(Icons.close, color: Cores.apagado, size: 20),
        onPressed: () => apagarComDesfazer(context, t.id),
      ),
    );
  }
}

// ======================= 3. Agenda de trabalho =======================
class TelaTrabalho extends StatelessWidget {
  const TelaTrabalho({super.key});
  @override
  Widget build(BuildContext context) {
    final js = Dados.i.doTipo(Tipo.trabalho)..sort(Dados.porData);
    final mes = mesDe(nav.mes);
    final doMes = js.where((j) => j.data.startsWith(mes) || j.dataFim.startsWith(mes)).toList();
    final estreito = MediaQuery.sizeOf(context).width < 700;
    final dias = [for (var k = 0; k < 7; k++) DateTime(nav.semana.year, nav.semana.month, nav.semana.day + k)];

    Widget coluna(DateTime d) {
      final ds = iso(d);
      final dj = js.where((j) => j.ocupa(ds)).toList();
      final rotulo = Text(
        '${diasCurtos[d.weekday - 1]} ${d.day}',
        style: TextStyle(
          fontSize: 13,
          color: ds == hoje() ? Cores.destaque : Cores.apagado,
          fontWeight: FontWeight.w500,
        ),
      );
      final itens = dj.isEmpty
          ? [const Text('livre', style: TextStyle(fontSize: 13, color: Cores.apagado))]
          : [
              for (final j in dj)
                InkWell(
                  onTap: () => detalheTrabalho(context, j.id),
                  child: Row(
                    children: [
                      Expanded(child: _Chip('${j.hora.isNotEmpty ? '${j.hora} ' : ''}${j.titulo}', true)),
                      AlertaChoque(Dados.i.choque(j).$1, tamanho: 16),
                    ],
                  ),
                ),
            ];
      return Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(10)),
        child: estreito
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 64, child: rotulo),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: itens),
                  ),
                ],
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 90),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [rotulo, const SizedBox(height: 4), ...itens],
                ),
              ),
      );
    }

    return ListView(
      padding: _pad(context),
      children: [
        Cabecalho(
          'Agenda de trabalho',
          acoes: [
            Botao('+ Trabalho', () => editar(context, Tipo.trabalho, iniciais: {'data': hoje()})),
          ],
        ),
        Subtitulo(
          'Semana',
          acoes: [Paginador(rotuloSemana(nav.semana), () => nav.mudarSemana(-1), () => nav.mudarSemana(1))],
        ),
        if (estreito)
          Column(children: [for (final d in dias) coluna(d)])
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final d in dias) Expanded(child: coluna(d))],
            ),
          ),
        Subtitulo(
          'Trabalhos do mês',
          acoes: [Paginador(nomeMes(nav.mes), () => nav.mudarMes(-1), () => nav.mudarMes(1))],
        ),
        if (doMes.isEmpty) const Vazio('Nenhum trabalho neste mês.'),
        for (final j in doMes)
          Linha(
            esquerda: Hora(diaMes(j.data)),
            titulo: j.titulo,
            sub: [
              horarioTrabalho(j),
              if (j.txt('local').isNotEmpty) j.txt('local'),
            ].where((e) => e.isNotEmpty).join(' · '),
            direita: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AlertaChoque(Dados.i.choque(j).$1),
                const SizedBox(width: 8),
                Valor(j.valor('cobrado'), Cores.verde),
              ],
            ),
            onTap: () => detalheTrabalho(context, j.id),
          ),
      ],
    );
  }
}

/// "22:00–17:00" ou, quando passa de um dia, "22:00 até 9/12 17:00".
String horarioTrabalho(Item j) {
  final ini = j.txt('inicio'), fim = j.txt('fim');
  if (j.dataFim != j.data) {
    final f = dataDe(j.dataFim);
    return '${ini.isNotEmpty ? '$ini ' : ''}até ${f.day}/${f.month}${fim.isNotEmpty ? ' $fim' : ''}';
  }
  if (ini.isEmpty) return '';
  return fim.isNotEmpty ? '$ini–$fim' : ini;
}

void detalheTrabalho(BuildContext context, String id) {
  final j = Dados.i.pegar(id);
  if (j == null) return;
  final d = dataDe(j.data);
  final sobra = j.valor('cobrado') - j.valor('freela');
  final linhas = <(String, Widget)>[
    (
      'Início',
      Text(
        '${diasLongos[d.weekday - 1]}, ${d.day} de ${meses[d.month - 1]}${j.txt('inicio').isNotEmpty ? ' às ${j.txt('inicio')}' : ''}',
      ),
    ),
    if (j.dataFim != j.data || j.txt('fim').isNotEmpty)
      (
        'Término',
        Text(() {
          final f = dataDe(j.dataFim);
          return '${diasLongos[f.weekday - 1]}, ${f.day} de ${meses[f.month - 1]}${j.txt('fim').isNotEmpty ? ' às ${j.txt('fim')}' : ''}';
        }()),
      ),
    if (j.txt('local').isNotEmpty) ('Local', Text(j.txt('local'))),
    if (j.txt('endereco').isNotEmpty || j.txt('local').isNotEmpty)
      (
        'Endereço',
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            if (j.txt('endereco').isNotEmpty)
              ehLink(j.txt('endereco')) ? const Text('Link do mapa') : SelectableText(j.txt('endereco')),
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              onPressed: () => abrirNoWaze(j.txt('endereco'), local: j.txt('local')),
              icon: const Icon(Icons.navigation_rounded, size: 18),
              label: const Text('Abrir no Waze'),
            ),
          ],
        ),
      ),
    if (j.txt('entrega').isNotEmpty)
      (
        'Entrega',
        Text(() {
          final e = dataDe(j.txt('entrega'));
          return '${diasLongos[e.weekday - 1]}, ${e.day} de ${meses[e.month - 1]}${j.txt('entregaHora').isNotEmpty ? ' até ${j.txt('entregaHora')}' : ''}';
        }()),
      ),
    ('Cobrei', Valor(j.valor('cobrado'), Cores.verde)),
    ('Freelancer', Valor(j.valor('freela'), Cores.vermelho)),
    ('Sobra', Valor(sobra, Cores.doSaldo(sobra))),
  ];
  showDialog(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Cores.linha),
      ),
      title: Text(j.titulo),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (r, v) in linhas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text(r, style: const TextStyle(color: Cores.apagado)),
                      ),
                      Expanded(child: v),
                    ],
                  ),
                ),
              if (j.txt('obs').isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(10)),
                  child: Text(j.txt('obs')),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Fechar', style: TextStyle(color: Cores.texto)),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(c);
            editar(context, Tipo.trabalho, id: id);
          },
          child: const Text('Editar'),
        ),
      ],
    ),
  );
}

// ======================= 4. Financeiro do trabalho =======================
class TelaFinanceiro extends StatelessWidget {
  const TelaFinanceiro({super.key});
  @override
  Widget build(BuildContext context) {
    final r = Dados.i.trabalhoDoMes(mesDe(nav.mes));
    return ListView(
      padding: _pad(context),
      children: [
        Cabecalho(
          'Financeiro do trabalho',
          acoes: [Paginador(nomeMes(nav.mes), () => nav.mudarMes(-1), () => nav.mudarMes(1))],
        ),
        Grade([
          Numero(
            'Trabalhos no mês',
            Text('${r.trabalhos.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          ),
          Numero('Total recebido', Valor(r.recebido, Cores.verde, tamanho: 22)),
          Numero('Pago a freelancers', Valor(r.freelas, Cores.vermelho, tamanho: 22)),
          Numero('Gastos do dia a dia', Valor(r.gastosDia, Cores.vermelho, tamanho: 22)),
        ]),
        Destaque('Lucro do mês', r.lucro),
        const Subtitulo('Trabalhos'),
        if (r.trabalhos.isEmpty) const Vazio('Nenhum trabalho neste mês.'),
        for (final j in r.trabalhos)
          Linha(
            esquerda: Hora(diaMes(j.data)),
            titulo: j.titulo,
            sub: 'Freelancer ${reais(j.valor('freela'))}',
            direita: Valor(j.valor('cobrado'), Cores.verde),
            onTap: () => detalheTrabalho(context, j.id),
          ),
        Subtitulo(
          'Gastos do dia a dia',
          acoes: [
            Botao(
              '+ Gasto',
              () => editar(context, Tipo.gastoTrabalho, iniciais: {'data': hoje()}),
              cor: Cores.vermelho,
            ),
          ],
        ),
        if (r.gastos.isEmpty) const Vazio('Nenhum gasto neste mês.'),
        for (final g in r.gastos)
          Linha(
            esquerda: Hora(diaMes(g.data)),
            titulo: g.titulo,
            direita: Valor(g.valor('valor'), Cores.vermelho),
            onTap: () => editar(context, Tipo.gastoTrabalho, id: g.id),
          ),
      ],
    );
  }
}

// ======================= 5. Meus gastos =======================
class TelaGastos extends StatelessWidget {
  const TelaGastos({super.key});
  @override
  Widget build(BuildContext context) {
    final mes = mesDe(nav.mes);
    final trab = Dados.i.trabalhoDoMes(mes);
    final gs = Dados.i.doTipo(Tipo.gastoPessoal).where((g) => g.data.startsWith(mes)).toList();
    final rs = Dados.i.doTipo(Tipo.recebimento).where((g) => g.data.startsWith(mes)).toList();
    // Assinaturas no cartão não aparecem aqui (só na fatura); as pagas em
    // dinheiro ou débito entram normalmente.
    final gastei = gs.fold<double>(0, (s, g) => s + g.valor('valor'));
    final recebi = rs.fold<double>(0, (s, g) => s + g.valor('valor'));
    final sobrou = trab.lucro + recebi - gastei;
    final porCat = <String, double>{};
    for (final g in gs) {
      final c = categorias.contains(g.txt('cat')) ? g.txt('cat') : 'Outros';
      porCat[c] = (porCat[c] ?? 0) + g.valor('valor');
    }
    // Previsão: assinaturas e gastos recorrentes que ainda vão sair neste mês.
    final aPagar = previstoAPagar(mes);
    final extra = aPagar.values.fold<double>(0, (s, v) => s + v);
    final previsto = gastei + extra;
    final sobraPrevista = trab.lucro + recebi - previsto;
    final total = <String, double>{...porCat};
    aPagar.forEach((c, v) => total[c] = (total[c] ?? 0) + v);
    final cats = total.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maior = cats.isEmpty || cats.first.value <= 0 ? 1.0 : cats.first.value;
    final lanc = [...rs, ...gs]..sort((a, b) => Dados.porData(b, a));

    return ListView(
      padding: _pad(context),
      children: [
        Cabecalho('Meus gastos', acoes: [Paginador(nomeMes(nav.mes), () => nav.mudarMes(-1), () => nav.mudarMes(1))]),
        Grade([
          Numero('Lucro do trabalho', Valor(trab.lucro, Cores.doSaldo(trab.lucro), tamanho: 22)),
          Numero('Outros recebimentos', Valor(recebi, Cores.verde, tamanho: 22)),
          Numero('Gastei', Valor(gastei, Cores.vermelho, tamanho: 22)),
          Numero('Previsto no mês', Valor(previsto, Cores.amarelo, tamanho: 22)),
        ]),
        Destaque('Sobrou no mês', sobrou),
        if (extra > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Sobra prevista no fim do mês  ',
                    style: TextStyle(color: Cores.apagado),
                  ),
                  TextSpan(
                    text: reais(sobraPrevista),
                    style: TextStyle(fontWeight: FontWeight.w600, color: Cores.doSaldo(sobraPrevista)),
                  ),
                  TextSpan(
                    text: '   (faltam ${reais(extra)} de gastos recorrentes)',
                    style: const TextStyle(color: Cores.apagado, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Botao('+ Recebi', () => editar(context, Tipo.recebimento, iniciais: {'data': hoje()}), cor: Cores.verde),
              Botao(
                '+ Gastei',
                () => editar(context, Tipo.gastoPessoal, iniciais: {'data': hoje()}),
                cor: Cores.vermelho,
              ),
            ],
          ),
        ),
        const Subtitulo('Por categoria'),
        if (cats.isEmpty) const Vazio('Nenhum gasto neste mês.'),
        for (final c in cats)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(TextSpan(children: [TextSpan(text: c.key)])),
                    ),
                    Valor(c.value, Cores.vermelho),
                  ],
                ),
                if ((aPagar[c.key] ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Previsto no mês · ${reais(porCat[c.key] ?? 0)} pago · ${reais(aPagar[c.key]!)} a pagar',
                            style: const TextStyle(fontSize: 12.5, color: Cores.apagado),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                // Barra: parte cheia = já pago; parte clara = ainda vai sair.
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 8,
                    child: Stack(
                      children: [
                        Container(color: Cores.cartao2),
                        FractionallySizedBox(
                          widthFactor: (c.value / maior).clamp(0.0, 1.0),
                          child: Container(color: Cores.vermelho.withValues(alpha: 0.35)),
                        ),
                        FractionallySizedBox(
                          widthFactor: ((porCat[c.key] ?? 0) / maior).clamp(0.0, 1.0),
                          child: Container(color: Cores.vermelho),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const Subtitulo('Lançamentos'),
        if (lanc.isEmpty) const Vazio('Nada lançado neste mês.'),
        for (final g in lanc)
          Linha(
            esquerda: Hora(diaMes(g.data)),
            titulo: g.titulo,
            sub: g.tipo == Tipo.recebimento ? 'Recebimento' : g.txt('cat'),
            direita: Valor(
              g.valor('valor'),
              g.tipo == Tipo.recebimento ? Cores.verde : Cores.vermelho,
              prefixo: g.tipo == Tipo.recebimento ? '+ ' : '− ',
            ),
            onTap: () => editar(context, g.tipo, id: g.id),
          ),
      ],
    );
  }
}

EdgeInsets _pad(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  final h = w < 600 ? 16.0 : 40.0;
  return EdgeInsets.fromLTRB(h, 12, h, 100);
}
