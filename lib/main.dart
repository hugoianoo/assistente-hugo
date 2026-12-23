import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_acrylic/flutter_acrylic.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'assinaturas.dart';
import 'atualizador.dart';
import 'comum.dart';
import 'cartao.dart';
import 'compras.dart';
import 'comandos.dart';
import 'contas.dart';
import 'dados.dart';
import 'escuta.dart';
import 'fala_widget.dart';
import 'lembretes.dart';
import 'firebase_options.dart';
import 'formularios.dart';
import 'login.dart';
import 'telas.dart';
import 'tema.dart';
import 'voz.dart';
import 'widget.dart';
import 'widget_android.dart';

/// true quando o app abre como widget (janelinha no canto da tela).
bool modoWidget = false;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  modoWidget = args.contains('--widget') && !kIsWeb && (Platform.isMacOS || Platform.isWindows);
  await initializeDateFormatting('pt_BR');
  if (modoWidget) await prepararJanelaWidget();
  await _janelaTranslucida();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // O widget roda ao lado do app: sem cache em disco, para os dois não brigarem pelo mesmo arquivo.
  if (modoWidget) FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  if (!kIsWeb && (Platform.isMacOS || Platform.isWindows)) iniciarAoLigar();
  // Só para testes no computador: usa um Firebase local, sem tocar nos dados reais.
  if (const bool.fromEnvironment('EMULADOR')) {
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
  }
  runApp(const AssistenteApp());
}

/// Mac e Windows: janela com fundo translúcido e desfocado.
Future<void> _janelaTranslucida() async {
  if (kIsWeb) return;
  if (Platform.isAndroid) {
    // Android: o tema da janela já mostra o papel de parede desfocado.
    janelaTranslucida = true;
    return;
  }
  if (!(Platform.isMacOS || Platform.isWindows)) return;
  try {
    await Window.initialize();
    if (Platform.isMacOS) {
      await Window.overrideMacOSBrightness(dark: true);
      await Window.setEffect(effect: WindowEffect.underWindowBackground);
      await Window.makeTitlebarTransparent();
      await Window.enableFullSizeContentView();
      await Window.hideTitle();
    } else {
      await Window.setEffect(effect: WindowEffect.acrylic, color: const Color(0x99201F1E), dark: true);
    }
    janelaTranslucida = true;
  } catch (_) {
    // Se o sistema não deixar, o app fica com fundo normal.
  }
}

class AssistenteApp extends StatelessWidget {
  const AssistenteApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Assistente',
    debugShowCheckedModeBanner: false,
    theme: temaEscuro(),
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
    home: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (c, s) {
        if (s.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (s.data == null) {
          Dados.i.parar();
          WidgetAndroid.limpar();
          if (modoWidget) return const WidgetSemConta();
          return const TelaLogin();
        }
        if (modoWidget) return TelaWidget(key: ValueKey(s.data!.uid));
        return Principal(key: ValueKey(s.data!.uid));
      },
    ),
  );
}

/// Itens do menu: (chave, nome no menu lateral, nome curto no celular, ícone).
const _menu = [
  ('agenda', 'Agenda do mês', 'Agenda', Icons.calendar_month_rounded),
  ('tarefas', 'Tarefas', 'Tarefas', Icons.task_alt_rounded),
  ('trabalho', 'Agenda de trabalho', 'Trabalho', Icons.photo_camera_rounded),
  ('financeiro', 'Financeiro do trabalho', 'Financeiro', Icons.insights_rounded),
  ('gastos', 'Meus gastos', 'Gastos', Icons.account_balance_wallet_rounded),
  ('recorrentes', 'Gastos recorrentes', 'Recorrentes', Icons.event_repeat_rounded),
  ('assinaturas', 'Assinaturas', 'Assinaturas', Icons.autorenew_rounded),
  ('cartao', 'Cartão de crédito', 'Cartão', Icons.credit_card_rounded),
  ('mercado', 'Mercado', 'Mercado', Icons.shopping_cart_rounded),
  ('desejos', 'Lista de desejos', 'Desejos', Icons.favorite_rounded),
];

/// A ordem do menu fica salva na nuvem (vale em todos os aparelhos).
const _idOrdemMenu = 'config_menu';

List<(String, String, String, IconData)> _menuNaOrdem() {
  final salva = (Dados.i.pegar(_idOrdemMenu)?.d['ordem'] as List?)?.cast<String>() ?? const [];
  final r = <(String, String, String, IconData)>[];
  for (final k in salva) {
    final m = _menu.where((e) => e.$1 == k).firstOrNull;
    if (m != null) r.add(m);
  }
  for (final m in _menu) {
    if (!r.contains(m)) r.add(m);
  }
  return r;
}

class Principal extends StatefulWidget {
  const Principal({super.key});
  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> {
  String _tela = 'agenda';

  @override
  void initState() {
    super.initState();
    Dados.i.iniciar();
    Lembretes.iniciar();
    Cobrancas.iniciar();
    Atualizador.i.verificar();
    WidgetAndroid.iniciar(_tocouNoWidget);
  }

  @override
  void dispose() {
    WidgetAndroid.parar();
    super.dispose();
  }

  /// Toque no widget da tela inicial do Android: abre o app no lugar certo.
  Future<void> _tocouNoWidget(Uri u) async {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    final id = u.queryParameters['id'];
    final aba = switch (u.host) {
      'nota' => 'notas',
      'trabalho' => 'trabalhos',
      'tarefa' => 'tarefas',
      _ => u.queryParameters['aba'],
    };
    final novo = u.host == 'novo';
    if (aba == 'notas') {
      final nota = novo ? await novaNota() : id;
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TelaNotas(nota: nota)));
      return;
    }
    setState(
      () => _tela = switch (aba) {
        'trabalhos' => 'trabalho',
        'mercado' => 'mercado',
        _ => 'tarefas',
      },
    );
    if (aba == 'mercado') return;
    // Falou no microfone do widget e faltou algo: abre preenchido para completar.
    if (u.host == 'completar') {
      final cmd = comandoDaAba(aba ?? '', u.queryParameters['texto'] ?? '');
      if (cmd != null) await editar(context, cmd.tipo, iniciais: cmd.campos);
      return;
    }
    if (novo) {
      await editar(context, aba == 'trabalhos' ? Tipo.trabalho : Tipo.tarefa);
      return;
    }
    final item = id == null ? null : Dados.i.pegar(id);
    if (item != null) abrirItem(context, item);
  }

  // Sem "const" de propósito: assim a tela se redesenha quando os dados mudam.
  Widget _corpo() => switch (_tela) {
    'tarefas' => TelaTarefas(),
    'trabalho' => TelaTrabalho(),
    'financeiro' => TelaFinanceiro(),
    'gastos' => TelaGastos(),
    'recorrentes' => TelaRecorrentes(),
    'assinaturas' => TelaAssinaturas(),
    'cartao' => TelaCartao(),
    'mercado' => TelaMercado(),
    'desejos' => TelaDesejos(),
    _ => TelaAgenda(),
  };

  void _irParaTipo(String tipo, Map<String, dynamic> c) {
    final d = (c['data'] ?? c['semana'] ?? hoje()).toString();
    nav.irPara(d);
    setState(
      () => _tela = switch (tipo) {
        Tipo.compromisso => 'agenda',
        Tipo.tarefa => 'tarefas',
        Tipo.trabalho => 'trabalho',
        Tipo.gastoTrabalho => 'financeiro',
        Tipo.gastoPessoal || Tipo.recebimento => 'gastos',
        Tipo.conta => 'recorrentes',
        Tipo.assinatura => 'assinaturas',
        Tipo.compraCartao => 'cartao',
        Tipo.desejo => 'desejos',
        Tipo.mercado => 'mercado',
        _ => _tela,
      },
    );
  }

  void _mudarOrdem(int de, int para) {
    final l = _menuNaOrdem().map((e) => e.$1).toList();
    l.insert(para, l.removeAt(de));
    Dados.i.salvar(_idOrdemMenu, {'t': 'cfg', 'ordem': l});
  }

  @override
  Widget build(BuildContext context) {
    final largo = MediaQuery.sizeOf(context).width >= 760;
    final menu = _menuNaOrdem();
    final sel = menu.indexWhere((m) => m.$1 == _tela);
    final conteudo = Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(largo ? 40 : 16, largo ? 28 : 12, largo ? 40 : 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: BarraComando(
                    aoEntender: _irParaTipo,
                    naTelaTarefas: () => _tela == 'tarefas',
                    naTelaMercado: () => _tela == 'mercado',
                    aoMercado: () => setState(() => _tela = 'mercado'),
                  ),
                ),
                if (!largo) ...[const SizedBox(width: 6), const _Conta(compacto: true)],
              ],
            ),
          ),
        ),
        const _AvisoAtualizacao(),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([Dados.i, nav]),
            builder: (_, _) => Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1240), child: _corpo()),
            ),
          ),
        ),
      ],
    );

    if (!largo) {
      return Scaffold(
        body: conteudo,
        bottomNavigationBar: NavigationBar(
          backgroundColor: janelaTranslucida ? Cores.lateral.withValues(alpha: 0.7) : Cores.lateral,
          indicatorColor: Cores.destaque.withValues(alpha: 0.18),
          height: 68,
          selectedIndex: sel < 0 ? 0 : sel,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          onDestinationSelected: (i) => setState(() => _tela = menu[i].$1),
          destinations: [
            for (final m in menu)
              NavigationDestination(
                icon: Icon(m.$4, color: Cores.apagado),
                selectedIcon: Icon(m.$4, color: Cores.destaque),
                label: m.$3,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 248,
            decoration: BoxDecoration(
              color: janelaTranslucida ? Cores.lateral.withValues(alpha: 0.55) : Cores.lateral,
              border: Border(right: BorderSide(color: linhaFina, width: 0.8)),
            ),
            // no Mac os botões da janela ficam por cima da barra lateral
            padding: EdgeInsets.fromLTRB(12, !kIsWeb && Platform.isMacOS ? 44 : 20, 12, 12),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: Cores.destaque, borderRadius: BorderRadius.circular(8)),
                          child: const Text(
                            'H',
                            style: TextStyle(color: Cores.lateral, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text('Assistente', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  // Segure e arraste um item para mudar a ordem.
                  Expanded(
                    child: ReorderableListView(
                      buildDefaultDragHandles: false,
                      onReorderItem: _mudarOrdem,
                      proxyDecorator: (filho, _, _) => Material(color: Colors.transparent, child: filho),
                      children: [
                        for (var i = 0; i < menu.length; i++)
                          ReorderableDelayedDragStartListener(
                            key: ValueKey(menu[i].$1),
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Material(
                                color: menu[i].$1 == _tela
                                    ? Cores.destaque.withValues(alpha: 0.14)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => setState(() => _tela = menu[i].$1),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          menu[i].$4,
                                          size: 21,
                                          color: menu[i].$1 == _tela ? Cores.destaque : Cores.apagado,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            menu[i].$2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: menu[i].$1 == _tela ? Cores.texto : Cores.apagado,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const _StatusSync(),
                  const _Conta(),
                ],
              ),
            ),
          ),
          Expanded(child: conteudo),
        ],
      ),
    );
  }
}

class _StatusSync extends StatelessWidget {
  const _StatusSync();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Dados.i,
    builder: (_, _) {
      final ok = !Dados.i.offline && !Dados.i.carregando;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: ok ? Cores.verde : Cores.amarelo, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                Dados.i.carregando ? 'Sincronizando…' : (ok ? 'Sincronizado' : 'Sem internet: salvo no aparelho'),
                style: const TextStyle(fontSize: 13, color: Cores.apagado),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Conta extends StatelessWidget {
  final bool compacto;
  const _Conta({this.compacto = false});

  Future<void> _escolher(BuildContext context, String v) async {
    if (v == 'sair') {
      await FirebaseAuth.instance.signOut();
      return;
    }
    if (v == 'widget') {
      await abrirWidget();
      return;
    }
    if (v == 'atualizar') {
      final nova = await Atualizador.i.verificar();
      if (!context.mounted) return;
      if (!nova) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Você já está com a versão mais nova.'), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return PopupMenuButton<String>(
      color: Cores.cartao,
      tooltip: 'Conta',
      onSelected: (v) => _escolher(context, v),
      itemBuilder: (_) => [
        if (compacto) PopupMenuItem(enabled: false, child: Text(email, style: const TextStyle(fontSize: 13))),
        if (Atualizador.suportado)
          PopupMenuItem(
            value: 'atualizar',
            child: Text('Procurar atualização${Atualizador.versao > 0 ? ' (versão ${Atualizador.versao})' : ''}'),
          ),
        if (!kIsWeb && (Platform.isMacOS || Platform.isWindows))
          const PopupMenuItem(value: 'widget', child: Text('Abrir o widget')),
        const PopupMenuItem(value: 'sair', child: Text('Sair da conta')),
      ],
      child: compacto
          ? Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: Cores.cartao, shape: BoxShape.circle),
              child: const Icon(Icons.person_rounded, color: Cores.apagado),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, size: 18, color: Cores.apagado),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      email,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Cores.apagado),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Faixa que aparece quando existe uma versão nova do app.
class _AvisoAtualizacao extends StatelessWidget {
  const _AvisoAtualizacao();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Atualizador.i,
    builder: (_, _) {
      final a = Atualizador.i;
      if (!a.temNova) return const SizedBox.shrink();
      final largo = MediaQuery.sizeOf(context).width >= 760;
      return Padding(
        padding: EdgeInsets.fromLTRB(largo ? 40 : 16, 0, largo ? 40 : 16, 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          decoration: BoxDecoration(
            color: Cores.destaque.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Cores.destaque.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              const Icon(Icons.system_update_rounded, color: Cores.destaque),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  a.baixando
                      ? 'Baixando versão nova… ${(a.progresso * 100).round()}%'
                      : (a.erro ?? 'Tem uma versão nova do app.'),
                ),
              ),
              if (!a.baixando) FilledButton(onPressed: a.instalar, child: const Text('Atualizar')),
            ],
          ),
        ),
      );
    },
  );
}

/// Barra no topo: fale ou escreva um pedido. O app entende, abre o
/// formulário já preenchido e você confere antes de salvar.
class BarraComando extends StatefulWidget {
  final void Function(String tipo, Map<String, dynamic> campos) aoEntender;

  /// Na tela de Tarefas, o que não for trabalho ou gasto vira tarefa.
  final bool Function() naTelaTarefas;

  /// Na tela do Mercado, tudo o que for dito vira item da lista.
  final bool Function()? naTelaMercado;

  /// Chamado quando a frase foi para a lista do mercado.
  final VoidCallback? aoMercado;

  /// Versão menor, para o widget.
  final bool compacta;
  const BarraComando({
    super.key,
    required this.aoEntender,
    required this.naTelaTarefas,
    this.naTelaMercado,
    this.aoMercado,
    this.compacta = false,
  });
  @override
  State<BarraComando> createState() => _BarraComandoState();
}

class _BarraComandoState extends State<BarraComando> {
  final _c = TextEditingController();
  final _fala = SpeechToText();
  bool _vozPronta = false;
  bool get _ouvindo => _escuta?.ativa ?? false;
  Escuta? _escuta;

  @override
  void dispose() {
    _escuta?.cancelar();
    _c.dispose();
    _fala.stop();
    super.dispose();
  }

  Future<void> _executar() async {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    // "Adicionar" + nome da aba manda em qualquer tela.
    final fixo = entenderComando(t, cartoes: {for (final c in Dados.i.doTipo(Tipo.cartao)) c.id: c.titulo});
    if (fixo != null && fixo.tipo != Tipo.mercado) {
      _c.clear();
      await _abrirFixo(fixo);
      return;
    }
    final mercado = fixo != null
        ? fixo.campos['texto'] as String
        : pedidoDeMercado(t) ?? (widget.naTelaMercado?.call() == true ? t : null);
    if (mercado != null && mercado.isEmpty) {
      _c.clear();
      widget.aoMercado?.call();
      aviso(context, 'Diga também os itens: "adicionar mercado arroz, feijão e leite".');
      return;
    }
    if (mercado != null) {
      _c.clear();
      adicionarAoMercado(mercado);
      widget.aoMercado?.call();
      aviso(context, 'Na lista do mercado: ${separarItens(mercado).join(', ')}');
      return;
    }
    final cmd = entender(t, preferirTarefa: widget.naTelaTarefas());
    _c.clear();
    widget.aoEntender(cmd.tipo, cmd.campos);
    await editar(context, cmd.tipo, iniciais: cmd.campos);
  }

  /// Abre o formulário da aba falada, já preenchido, para conferir e salvar.
  Future<void> _abrirFixo(Comando cmd) async {
    final c = cmd.campos;
    widget.aoEntender(cmd.tipo, c);
    switch (cmd.tipo) {
      case Tipo.assinatura:
        await editarAssinatura(context, null, {...c, 'cat': daLista(tiposAssinatura, c['cat'] as String?) ?? ''});
      case Tipo.conta:
        await editarConta(context, null, c);
      case Tipo.compraCartao:
        if (Dados.i.doTipo(Tipo.cartao).isEmpty) {
          aviso(context, 'Cadastre primeiro o seu cartão na aba Cartão de crédito.');
        } else {
          await editarCompra(context, null, c);
        }
      case Tipo.desejo:
        await editarDesejo(context, null, {...c, 'cat': daLista(categoriasDesejo, c['cat'] as String?) ?? ''});
      default:
        await editar(context, cmd.tipo, iniciais: c);
    }
  }

  Future<void> _microfone() async {
    if (_ouvindo) {
      await _escuta!.parar();
      return;
    }
    try {
      _vozPronta =
          _vozPronta ||
          await _fala.initialize(
            onStatus: (st) {
              if (st == 'notListening' || st == 'done') _escuta?.parou();
            },
            onError: (e) => _escuta?.erro(e.errorMsg),
          );
    } catch (_) {
      _vozPronta = false;
    }
    if (!mounted) return;
    if (!_vozPronta) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não consegui usar o microfone. Confira a permissão nos ajustes do aparelho.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _c.clear();
    final escuta = Escuta(
      ligar: () async {
        if (_fala.isListening) await _fala.stop();
        await _fala.listen(
          listenOptions: SpeechListenOptions(localeId: 'pt_BR', partialResults: true, listenMode: ListenMode.dictation),
          onResult: (r) => _escuta?.resultado(r.recognizedWords, fim: r.finalResult),
        );
      },
      desligar: _fala.stop,
      aoMudar: (t) {
        if (mounted) _c.text = t;
      },
      aoTerminar: (t, erro) {
        if (!mounted) return;
        setState(() {});
        if (t.isNotEmpty) {
          // Mesmo com erro no fim, aproveita o que já foi entendido.
          _c.text = t;
          _executar();
        } else {
          aviso(
            context,
            erro == null
                ? 'Não ouvi nada. Toque no microfone e fale de novo.'
                : erro.contains('network')
                ? 'A voz precisa de internet. Confira a conexão e tente de novo.'
                : 'O microfone falhou ($erro). Tente de novo ou escreva o comando.',
          );
        }
      },
    );
    setState(() => _escuta = escuta);
    await escuta.comecar();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: widget.compacta ? const EdgeInsets.fromLTRB(4, 2, 2, 2) : const EdgeInsets.fromLTRB(8, 3, 3, 3),
    decoration: BoxDecoration(
      color: Cores.cartao.withValues(alpha: widget.compacta ? 0.7 : 0.85),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: _ouvindo ? Cores.vermelho : linhaFina, width: 0.8),
      boxShadow: widget.compacta
          ? null
          : [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 10, offset: const Offset(0, 3))],
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _c,
            onSubmitted: (_) => _executar(),
            style: TextStyle(fontSize: widget.compacta ? 12.5 : 14),
            decoration: InputDecoration(
              hintText: widget.compacta
                  ? 'Fale ou escreva…'
                  : 'Fale ou escreva: adicionar trabalho aniversário da Júlia, local…, data…',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: widget.compacta ? 8 : 10,
                vertical: widget.compacta ? 4 : 6,
              ),
            ),
          ),
        ),
        _BotaoRedondo(
          icone: _ouvindo ? Icons.stop_rounded : Icons.mic_rounded,
          fundo: _ouvindo ? Cores.vermelho : Cores.cartao2,
          dica: _ouvindo ? 'Parar' : 'Falar',
          onTap: _microfone,
          lado: widget.compacta ? 22 : 30,
        ),
        SizedBox(width: widget.compacta ? 3 : 4),
        _BotaoRedondo(
          icone: Icons.arrow_upward_rounded,
          fundo: Cores.destaque,
          cor: Cores.lateral,
          dica: 'Enviar',
          onTap: _executar,
          lado: widget.compacta ? 22 : 30,
        ),
      ],
    ),
  );
}

class _BotaoRedondo extends StatelessWidget {
  final IconData icone;
  final Color fundo;
  final Color? cor;
  final String dica;
  final VoidCallback onTap;
  final double lado;
  const _BotaoRedondo({
    required this.icone,
    required this.fundo,
    this.cor,
    required this.dica,
    required this.onTap,
    this.lado = 44,
  });
  @override
  Widget build(BuildContext context) => Tooltip(
    message: dica,
    child: Material(
      color: fundo,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: lado,
          height: lado,
          child: Icon(icone, size: lado * (lado <= 30 ? 0.6 : 0.45), color: cor),
        ),
      ),
    ),
  );
}
