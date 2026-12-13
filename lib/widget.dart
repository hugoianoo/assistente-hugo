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
import 'telas.dart' show itensDoDia, abrirItem;

/// Janela pequena do widget (Mac e Windows): fica no canto da tela,
/// abre sozinha ao ligar o computador e mostra o dia sem abrir o app inteiro.
Future<void> prepararJanelaWidget() async {
  // No Mac o tamanho, o canto e a memória do lugar são feitos no lado nativo.
  if (Platform.isMacOS) return;
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      title: 'Assistente — widget',
      size: Size(330, 560),
      minimumSize: Size(190, 170),
      skipTaskbar: true,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
      backgroundColor: Colors.transparent,
    ),
    () async {
      final r = await _tamanhoSalvo();
      if (r != null) {
        await windowManager.setBounds(r);
      } else {
        await windowManager.setAlignment(Alignment.topRight);
      }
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

Future<Rect?> _tamanhoSalvo() async {
  try {
    final j = jsonDecode(await (await _arquivoTamanho()).readAsString()) as Map<String, dynamic>;
    final r = Rect.fromLTWH(
      (j['x'] as num).toDouble(),
      (j['y'] as num).toDouble(),
      (j['w'] as num).toDouble(),
      (j['h'] as num).toDouble(),
    );
    return r.width >= 150 && r.height >= 150 ? r : null;
  } catch (_) {
    return null;
  }
}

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
                  builder: (_, _) => _aba == 0 ? _Hoje(pequeno: pequeno) : const _Notas(),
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

/// Aba "Hoje": primeiro as tarefas do dia, depois a agenda (pessoal e trabalhos).
class _Hoje extends StatelessWidget {
  final bool pequeno;
  const _Hoje({required this.pequeno});

  @override
  Widget build(BuildContext context) {
    final h = hoje();
    final semana = iso(segunda(DateTime.now()));
    final tarefas =
        Dados.i.doTipo(Tipo.tarefa).where((t) {
          if (t.feita && t.data != h) return false;
          if (t.data.isNotEmpty) return t.data == h;
          return (t.txt('semana').isEmpty ? semana : t.txt('semana')) == semana;
        }).toList()..sort((a, b) {
          final f = (a.feita ? 1 : 0) - (b.feita ? 1 : 0);
          if (f != 0) return f;
          return (a.hora.isEmpty ? '99' : a.hora).compareTo(b.hora.isEmpty ? '99' : b.hora);
        });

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
        _Titulo('Tarefas de hoje', pequeno),
        if (tarefas.isEmpty) _Nada('Nenhuma tarefa para hoje.', fonte),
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
            detalhe: t.hora.isNotEmpty ? t.hora : null,
            riscado: t.feita,
            fonte: fonte,
            onTap: () => editar(context, Tipo.tarefa, id: t.id),
          ),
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

/// Aba "Notas": um bloco de notas simples, salvo na nuvem como o resto.
class _Notas extends StatefulWidget {
  const _Notas();
  @override
  State<_Notas> createState() => _NotasState();
}

class _NotasState extends State<_Notas> {
  static const _id = 'bloco_notas';
  final _c = TextEditingController();
  final _foco = FocusNode();
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _c.text = Dados.i.pegar(_id)?.txt('texto') ?? '';
    Dados.i.addListener(_daNuvem);
  }

  // Se a nota mudou em outro aparelho e não estou digitando, atualiza.
  void _daNuvem() {
    final t = Dados.i.pegar(_id)?.txt('texto') ?? '';
    if (!_foco.hasFocus && t != _c.text) _c.text = t;
  }

  void _mudou(String t) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 800), () {
      Dados.i.salvar(_id, {'t': Tipo.nota, 'texto': t, 'data': hoje()});
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    if (_espera != null) Dados.i.salvar(_id, {'t': Tipo.nota, 'texto': _c.text, 'data': hoje()});
    Dados.i.removeListener(_daNuvem);
    _c.dispose();
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    focusNode: _foco,
    onChanged: _mudou,
    maxLines: null,
    expands: true,
    textAlignVertical: TextAlignVertical.top,
    textCapitalization: TextCapitalization.sentences,
    style: const TextStyle(fontSize: 14, height: 1.4),
    decoration: InputDecoration(hintText: 'Escreva suas notas aqui…', fillColor: Cores.cartao.withValues(alpha: 0.6)),
  );
}
