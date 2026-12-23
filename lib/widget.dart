// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart';

import 'comum.dart';
import 'dados.dart';
import 'formularios.dart';
import 'atualizador.dart';
import 'main.dart' show BarraComando;
import 'tema.dart';
import 'telas.dart' show abrirItem, itensDoDia, listaDeTarefas, quandoDaTarefa;

/// Janela pequena do widget (Mac e Windows): fica no canto da tela,
/// abre sozinha ao ligar o computador e mostra o dia sem abrir o app inteiro.
Future<void> prepararJanelaWidget() async {
  // No Mac o tamanho, o canto e a memória do lugar são feitos no lado nativo.
  if (Platform.isMacOS) return;
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      title: 'Assistente — widget',
      // Tamanho e lugar: o Windows lembra sozinho (lado nativo).
      minimumSize: Size(190, 170),
      skipTaskbar: true,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
      backgroundColor: Colors.transparent,
    ),
    () async {
      // Sem barra de título: some com os botões fechar/minimizar/maximizar.
      // (O estilo "hidden" sozinho não tira os botões no Windows.)
      await windowManager.setAsFrameless();
      await windowManager.setSkipTaskbar(true);
      await windowManager.show();
      // Garante de novo depois que a janela já apareceu.
      Future.delayed(const Duration(milliseconds: 600), () async {
        await windowManager.setAsFrameless();
        await windowManager.setSkipTaskbar(true);
      });
    },
  );
}

// Lembra onde o widget ficou e o tamanho dele.
Future<File> _arquivoTamanho() async => File('${(await getApplicationSupportDirectory()).path}/widget.json');

Future<void> _salvarTamanho() async {
  try {
    final r = await windowManager.getBounds();
    final f = await _arquivoTamanho();
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode({'x': r.left, 'y': r.top, 'w': r.width, 'h': r.height}));
  } catch (_) {}
}

/// Faz o widget abrir sozinho quando o computador liga.
/// Só na versão instalada (não na de desenvolvimento).
Future<void> iniciarAoLigar() async {
  try {
    final exe = Platform.resolvedExecutable;
    if (Platform.isMacOS) {
      final app = File(exe).parent.parent.parent.path;
      if (!app.startsWith('/Applications/')) return;
      final casa = Platform.environment['HOME'];
      if (casa == null) return;
      final f = File('$casa/Library/LaunchAgents/com.hugo.assistente.widget.plist');
      final conteudo =
          '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.hugo.assistente.widget</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/open</string><string>-n</string><string>$app</string>
    <string>--args</string><string>--widget</string>
  </array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
''';
      if (await f.exists() && await f.readAsString() == conteudo) return;
      await f.parent.create(recursive: true);
      await f.writeAsString(conteudo);
    } else if (Platform.isWindows) {
      if (Atualizador.versao == 0) return;
      await Process.run('reg', [
        'add', r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run', //
        '/v', 'AssistenteWidget', '/t', 'REG_SZ', '/d', '"$exe" --widget', '/f',
      ]);
    }
  } catch (_) {}
}

/// Abre o widget a partir do app (Mac e Windows).
Future<void> abrirWidget() async {
  final exe = Platform.resolvedExecutable;
  if (Platform.isMacOS) {
    final app = File(exe).parent.parent.parent.path;
    await Process.start('open', ['-n', app, '--args', '--widget'], mode: ProcessStartMode.detached);
  } else {
    await Process.start(exe, const ['--widget'], mode: ProcessStartMode.detached);
  }
}

/// Widget sem conta: pede para entrar pelo app.
class WidgetSemConta extends StatelessWidget {
  const WidgetSemConta({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: DragToMoveArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Entre na sua conta pelo app.', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: abrirAppCompleto, child: const Text('Abrir o Assistente')),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Abre o app completo (outra janela).
Future<void> abrirAppCompleto() async {
  final exe = Platform.resolvedExecutable;
  if (Platform.isMacOS) {
    // .../Assistente.app/Contents/MacOS/Assistente → .../Assistente.app
    final app = File(exe).parent.parent.parent.path;
    await Process.start('open', ['-n', app], mode: ProcessStartMode.detached);
  } else {
    await Process.start(exe, const [], mode: ProcessStartMode.detached);
  }
}

class TelaWidget extends StatefulWidget {
  const TelaWidget({super.key});
  @override
  State<TelaWidget> createState() => _TelaWidgetState();
}

class _TelaWidgetState extends State<TelaWidget> with WindowListener {
  int _aba = 0; // 0 = Hoje, 1 = Notas
  String? _nota; // aba de nota aberta
  Timer? _salvar;
  Timer? _virarDia;

  @override
  void initState() {
    super.initState();
    Dados.i.iniciar();
    windowManager.addListener(this);
    // Redesenha de tempos em tempos, para "hoje" mudar sozinho à meia-noite.
    _virarDia = Timer.periodic(const Duration(minutes: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    _salvar?.cancel();
    _virarDia?.cancel();
    super.dispose();
  }

  void _guardar() {
    if (Platform.isMacOS) return;
    _salvar?.cancel();
    _salvar = Timer(const Duration(milliseconds: 600), _salvarTamanho);
  }

  @override
  void onWindowResized() => _guardar();
  @override
  void onWindowMoved() => _guardar();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (c, k) {
        final pequeno = k.maxWidth < 260 || k.maxHeight < 320;
        return Padding(
          padding: EdgeInsets.all(pequeno ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // topo: arrastar para mover, abas e botão de abrir o app
              DragToMoveArea(
                child: Row(
                  children: [
                    if (!pequeno) ...[
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Cores.destaque, borderRadius: BorderRadius.circular(7)),
                        child: const Text(
                          'H',
                          style: TextStyle(color: Cores.lateral, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _Aba('Hoje', _aba == 0, () => setState(() => _aba = 0)),
                    const SizedBox(width: 4),
                    _Aba('Notas', _aba == 1, () => setState(() => _aba = 1)),
                    const Spacer(),
                    if (_aba == 1)
                      ListenableBuilder(
                        listenable: Dados.i,
                        builder: (_, _) {
                          final n = notasOcultas().length;
                          return IconButton(
                            tooltip: 'Notas ocultas',
                            visualDensity: VisualDensity.compact,
                            icon: Badge(
                              isLabelVisible: n > 0,
                              label: Text('$n'),
                              backgroundColor: Cores.cartao2,
                              textColor: Cores.texto,
                              child: const Icon(Icons.visibility_off_outlined, size: 18, color: Cores.apagado),
                            ),
                            onPressed: () => verNotasOcultas(context, (id) => setState(() => _nota = id)),
                          );
                        },
                      ),
                    IconButton(
                      tooltip: 'Abrir o Assistente',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.open_in_new_rounded, size: 18, color: Cores.apagado),
                      onPressed: abrirAppCompleto,
                    ),
                  ],
                ),
              ),
              SizedBox(height: pequeno ? 6 : 10),
              Expanded(
                child: ListenableBuilder(
                  listenable: Dados.i,
                  builder: (_, _) => _aba == 0
                      ? _Hoje(pequeno: pequeno)
                      : _Notas(atual: _nota, aoEscolher: (id) => setState(() => _nota = id)),
                ),
              ),
              SizedBox(height: pequeno ? 6 : 10),
              BarraComando(aoEntender: (_, _) {}, naTelaTarefas: () => _aba == 0, compacta: true),
            ],
          ),
        );
      },
    ),
  );
}

class _Aba extends StatelessWidget {
  final String t;
  final bool sel;
  final VoidCallback onTap;
  const _Aba(this.t, this.sel, this.onTap);
  @override
  Widget build(BuildContext context) => Material(
    color: sel ? Cores.destaque.withValues(alpha: 0.18) : Colors.transparent,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Text(
          t,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: sel ? Cores.destaque : Cores.apagado),
        ),
      ),
    ),
  );
}

/// Aba "Hoje": primeiro as tarefas (todas, por dia), depois a agenda (pessoal e trabalhos).
class _Hoje extends StatelessWidget {
  final bool pequeno;
  const _Hoje({required this.pequeno});

  @override
  Widget build(BuildContext context) {
    final semanas = listaDeTarefas(Dados.i.doTipo(Tipo.tarefa)).semanas;

    // agenda dos próximos 7 dias
    final hojeD = DateTime.now();
    final dias = <(String, List<Item>)>[];
    for (var k = 0; k < 7; k++) {
      final d = iso(DateTime(hojeD.year, hojeD.month, hojeD.day + k));
      final its = itensDoDia(d);
      if (its.isNotEmpty) dias.add((d, its));
    }

    final fonte = pequeno ? 12.5 : 14.0;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Titulo('Tarefas', pequeno),
        if (semanas.isEmpty) _Nada('Nenhuma tarefa.', fonte),
        // A mesma lista do app: um espaço maior entre uma semana e outra.
        for (final (i, tarefas) in semanas.indexed) ...[
          if (i > 0) SizedBox(height: pequeno ? 10 : 16),
          for (final t in tarefas)
            _Linha(
              esquerda: SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: t.feita,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) => Dados.i.salvar(t.id, {...t.d, 'feita': v ?? false}),
                ),
              ),
              texto: t.titulo,
              detalhe: quandoDaTarefa(t).isEmpty ? null : quandoDaTarefa(t),
              riscado: t.feita,
              fonte: fonte,
              onTap: () => editar(context, Tipo.tarefa, id: t.id),
            ),
        ],
        SizedBox(height: pequeno ? 8 : 14),
        _Titulo('Agenda e trabalhos', pequeno),
        if (dias.isEmpty) _Nada('Nada marcado nos próximos 7 dias.', fonte),
        for (final (d, its) in dias) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              _rotuloDia(d),
              style: TextStyle(fontSize: fonte - 1.5, color: Cores.apagado),
            ),
          ),
          for (final e in its)
            _Linha(
              esquerda: Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: e.tipo == Tipo.trabalho ? Cores.trabalho : Cores.apagado,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              texto: e.titulo,
              detalhe: e.data == d ? (e.hora.isNotEmpty ? e.hora : null) : 'todo',
              alerta: Dados.i.choque(e).$1,
              fonte: fonte,
              onTap: () => abrirItem(context, e),
            ),
        ],
      ],
    );
  }

  static String _rotuloDia(String d) {
    final x = dataDe(d);
    final h = DateTime.now();
    final dif = DateTime(x.year, x.month, x.day).difference(DateTime(h.year, h.month, h.day)).inDays;
    final nome = dif == 0 ? 'Hoje' : (dif == 1 ? 'Amanhã' : maiuscula(diasLongos[x.weekday - 1]));
    return '$nome, ${x.day}/${x.month}';
  }
}

class _Titulo extends StatelessWidget {
  final String t;
  final bool pequeno;
  const _Titulo(this.t, this.pequeno);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(t, style: estiloTitulo(pequeno ? 15 : 18)),
  );
}

class _Nada extends StatelessWidget {
  final String t;
  final double fonte;
  const _Nada(this.t, this.fonte);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      t,
      style: TextStyle(fontSize: fonte - 1, color: Cores.apagado),
    ),
  );
}

class _Linha extends StatelessWidget {
  final Widget esquerda;
  final String texto;
  final String? detalhe;
  final bool riscado;
  final int alerta;
  final double fonte;
  final VoidCallback? onTap;
  const _Linha({
    required this.esquerda,
    required this.texto,
    this.detalhe,
    this.riscado = false,
    this.alerta = 0,
    required this.fonte,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Material(
      color: Cores.cartao.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: alerta > 0 ? corDoChoque(alerta).withValues(alpha: 0.6) : linhaFina, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            children: [
              esquerda,
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fonte,
                    decoration: riscado ? TextDecoration.lineThrough : null,
                    color: riscado ? Cores.apagado : Cores.texto,
                  ),
                ),
              ),
              if (detalhe != null) ...[
                const SizedBox(width: 6),
                Text(
                  detalhe!,
                  style: TextStyle(fontSize: fonte - 1.5, color: Cores.apagado),
                ),
              ],
              if (alerta > 0) ...[const SizedBox(width: 6), AlertaChoque(alerta, tamanho: 16)],
            ],
          ),
        ),
      ),
    ),
  );
}

// ======================= Notas em abas =======================
//
// Cada nota é um item {t:'nota', texto, nome, oculta, ordem}.
// As abas ficam como no Chrome: um do lado do outro, rolando para o lado.
// O X de uma aba oculta a nota (não apaga). As ocultas ficam no botão do topo.

List<Item> notasVisiveis() => ordenarNotas(Dados.i.doTipo(Tipo.nota).where((n) => n.d['oculta'] != true));
List<Item> ordenarNotas(Iterable<Item> notas) => notas.toList()..sort(_porOrdem);
List<Item> notasOcultas() => Dados.i.doTipo(Tipo.nota).where((n) => n.d['oculta'] == true).toList()..sort(_porOrdem);
int _porOrdem(Item a, Item b) => numero(a.d['ordem']).compareTo(numero(b.d['ordem']));

String nomeDaNota(Item n) {
  if (n.txt('nome').isNotEmpty) return n.txt('nome');
  final linha = n.txt('texto').trim().split('\n').first.trim();
  if (linha.isEmpty) return 'Nota';
  return linha.length > 18 ? '${linha.substring(0, 18)}…' : linha;
}

Future<String> novaNota() async {
  final id = Dados.novoId();
  await Dados.i.salvar(id, {
    't': Tipo.nota,
    'texto': '',
    'nome': '',
    'oculta': false,
    'ordem': DateTime.now().millisecondsSinceEpoch,
    'data': hoje(),
  });
  return id;
}

Future<void> _ocultar(String id, bool oculta) async {
  final n = Dados.i.pegar(id);
  if (n == null) return;
  await Dados.i.salvar(id, {...n.d, 'oculta': oculta});
}

Future<void> _renomear(BuildContext context, Item n) async {
  final c = TextEditingController(text: n.txt('nome'));
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Nome da aba'),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Sem nome: usa a 1ª linha da nota'),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Salvar')),
      ],
    ),
  );
  if (r == null) return;
  await Dados.i.salvar(n.id, {...n.d, 'nome': r.trim()});
}

/// Botão do topo: lista as notas ocultas para mostrar de volta ou apagar.
Future<void> verNotasOcultas(BuildContext context, ValueChanged<String> aoMostrar) async {
  await showDialog(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: Dados.i,
      builder: (ctx, _) {
        final ocultas = notasOcultas();
        return AlertDialog(
          title: const Text('Notas ocultas'),
          content: SizedBox(
            width: 340,
            child: ocultas.isEmpty
                ? const Text('Nenhuma nota oculta.', style: TextStyle(color: Cores.apagado))
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final n in ocultas)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(nomeDaNota(n), maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: n.txt('texto').trim().isEmpty
                              ? null
                              : Text(
                                  n.txt('texto').trim(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Cores.apagado, fontSize: 12.5),
                                ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Apagar de vez',
                                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Cores.vermelho),
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: ctx,
                                    builder: (c2) => AlertDialog(
                                      title: Text('Apagar "${nomeDaNota(n)}"?'),
                                      content: const Text('A nota some para sempre.'),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(c2, false),
                                          child: const Text('Cancelar'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(backgroundColor: Cores.vermelho),
                                          onPressed: () => Navigator.pop(c2, true),
                                          child: const Text('Apagar'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok == true) await Dados.i.apagar(n.id);
                                },
                              ),
                              FilledButton(
                                onPressed: () async {
                                  await _ocultar(n.id, false);
                                  aoMostrar(n.id);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                                child: const Text('Mostrar'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))],
        );
      },
    ),
  );
}

/// As notas numa tela do app (no celular, abre pelo widget da tela inicial).
class TelaNotas extends StatefulWidget {
  final String? nota;
  const TelaNotas({super.key, this.nota});
  @override
  State<TelaNotas> createState() => _TelaNotasState();
}

class _TelaNotasState extends State<TelaNotas> {
  late String? _nota = widget.nota;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notas'),
      actions: [
        IconButton(
          tooltip: 'Notas ocultas',
          icon: const Icon(Icons.visibility_off_outlined, color: Cores.apagado),
          onPressed: () => verNotasOcultas(context, (id) => setState(() => _nota = id)),
        ),
      ],
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: ListenableBuilder(
          listenable: Dados.i,
          builder: (_, _) => _Notas(atual: _nota, aoEscolher: (id) => setState(() => _nota = id)),
        ),
      ),
    ),
  );
}

class _Notas extends StatefulWidget {
  final String? atual;
  final ValueChanged<String?> aoEscolher;
  const _Notas({required this.atual, required this.aoEscolher});
  @override
  State<_Notas> createState() => _NotasState();
}

class _NotasState extends State<_Notas> {
  final _c = TextEditingController();
  final _foco = FocusNode();
  final _rolagem = ScrollController();
  Timer? _espera;
  String? _id; // nota que está no campo de texto

  @override
  void initState() {
    super.initState();
    Dados.i.addListener(_daNuvem);
    _carregar();
  }

  @override
  void didUpdateWidget(_Notas old) {
    super.didUpdateWidget(old);
    if (old.atual != widget.atual) _carregar();
  }

  /// Nota escolhida (ou a primeira visível, ou cria uma se não tiver nenhuma).
  String? get _escolhida {
    final vis = notasVisiveis();
    if (vis.any((n) => n.id == widget.atual)) return widget.atual;
    return vis.isEmpty ? null : vis.first.id;
  }

  void _carregar() {
    _gravarAgora();
    _id = _escolhida;
    _c.text = _id == null ? '' : (Dados.i.pegar(_id!)?.txt('texto') ?? '');
  }

  // Se a nota mudou em outro aparelho e não estou digitando, atualiza.
  void _daNuvem() {
    if (!mounted) return;
    if (_escolhida != _id) {
      setState(_carregar);
      return;
    }
    if (_id == null) return;
    final t = Dados.i.pegar(_id!)?.txt('texto') ?? '';
    if (!_foco.hasFocus && t != _c.text) _c.text = t;
  }

  void _gravarAgora() {
    if (_espera == null || _id == null) return;
    _espera!.cancel();
    _espera = null;
    final n = Dados.i.pegar(_id!);
    if (n != null) Dados.i.salvar(_id!, {...n.d, 'texto': _c.text, 'data': hoje()});
  }

  void _mudou(String t) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 800), _gravarAgora);
  }

  Future<void> _nova() async {
    _gravarAgora();
    final id = await novaNota();
    widget.aoEscolher(id);
    await Future.delayed(const Duration(milliseconds: 50));
    if (_rolagem.hasClients) _rolagem.jumpTo(_rolagem.position.maxScrollExtent);
    _foco.requestFocus();
  }

  Future<void> _ocultarAba(Item n) async {
    _gravarAgora();
    final vis = notasVisiveis();
    final i = vis.indexWhere((e) => e.id == n.id);
    await _ocultar(n.id, true);
    if (n.id == _id) {
      final resto = vis.where((e) => e.id != n.id).toList();
      widget.aoEscolher(resto.isEmpty ? null : resto[(i).clamp(0, resto.length - 1)].id);
    }
    if (mounted) aviso(context, 'Nota oculta.', desfazer: () => _ocultar(n.id, false));
  }

  Future<void> _menu(Item n, Offset onde) async {
    final r = await showMenu<String>(
      context: context,
      color: Cores.cartao,
      position: RelativeRect.fromLTRB(onde.dx, onde.dy, onde.dx, onde.dy),
      items: const [
        PopupMenuItem(value: 'nome', child: Text('Renomear')),
        PopupMenuItem(value: 'ocultar', child: Text('Ocultar')),
      ],
    );
    if (!mounted) return;
    if (r == 'nome') await _renomear(context, n);
    if (r == 'ocultar') await _ocultarAba(n);
  }

  @override
  void dispose() {
    _gravarAgora();
    Dados.i.removeListener(_daNuvem);
    _c.dispose();
    _foco.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vis = notasVisiveis();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Abas das notas (rolam para o lado quando são muitas).
        SizedBox(
          height: 30,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  controller: _rolagem,
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final n in vis)
                      _AbaNota(
                        nome: nomeDaNota(n),
                        ativa: n.id == _id,
                        aoTocar: () {
                          _gravarAgora();
                          widget.aoEscolher(n.id);
                        },
                        aoFechar: () => _ocultarAba(n),
                        aoMenu: (p) => _menu(n, p),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Nova nota',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.add_rounded, size: 20, color: Cores.destaque),
                onPressed: _nova,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _id == null
              ? Center(
                  child: TextButton.icon(
                    onPressed: _nova,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nova nota'),
                  ),
                )
              : TextField(
                  controller: _c,
                  focusNode: _foco,
                  onChanged: _mudou,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                  decoration: InputDecoration(
                    hintText: 'Escreva suas notas aqui…',
                    fillColor: Cores.cartao.withValues(alpha: 0.6),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Uma aba de nota, no jeito do Chrome: nome + X (o X oculta).
/// Botão direito (ou segurar) abre Renomear / Ocultar. Duplo clique renomeia.
class _AbaNota extends StatelessWidget {
  final String nome;
  final bool ativa;
  final VoidCallback aoTocar, aoFechar;
  final ValueChanged<Offset> aoMenu;
  const _AbaNota({
    required this.nome,
    required this.ativa,
    required this.aoTocar,
    required this.aoFechar,
    required this.aoMenu,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: GestureDetector(
      onSecondaryTapDown: (d) => aoMenu(d.globalPosition),
      onLongPressStart: (d) => aoMenu(d.globalPosition),
      child: Material(
        color: ativa ? Cores.cartao2 : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: ativa ? Cores.destaque.withValues(alpha: 0.5) : Cores.linha, width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.only(left: 10, right: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: ativa ? Cores.texto : Cores.apagado),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: aoFechar,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 14, color: Cores.apagado),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
