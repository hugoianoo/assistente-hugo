import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'dados.dart';
import 'firebase_options.dart';
import 'telas.dart' show listaDeTarefas, quandoDaTarefa;
import 'tema.dart';
import 'widget.dart' show nomeDaNota, ordenarNotas;

/// O que aparece no widget da tela inicial do Android, já pronto para desenhar.
/// (Quem desenha é a parte nativa: WidgetAssistente.kt e ListaWidget.kt.)
Map<String, dynamic> conteudoDoWidget(Iterable<Item> itens, {DateTime? agora}) {
  final h = iso(agora ?? DateTime.now());
  final semanas = listaDeTarefas(itens.where((e) => e.tipo == Tipo.tarefa), agora: agora).semanas;
  // Trabalhos de hoje em diante (um de vários dias fica até o último dia).
  final trabalhos = itens.where((e) => e.tipo == Tipo.trabalho && e.dataFim.compareTo(h) >= 0).toList()
    ..sort(Dados.porData);
  final notas = ordenarNotas(itens.where((e) => e.tipo == Tipo.nota && e.d['oculta'] != true));
  return {
    'tarefas': [
      for (final (i, s) in semanas.indexed)
        for (final (k, t) in s.indexed)
          {
            'id': t.id,
            'titulo': t.titulo,
            'detalhe': quandoDaTarefa(t),
            'feita': t.feita,
            if (i > 0 && k == 0) 'espaco': true,
          },
    ],
    'trabalhos': [
      for (final t in trabalhos) {'id': t.id, 'titulo': t.titulo, 'detalhe': detalheDoTrabalho(t, h)},
    ],
    'notas': [
      for (final n in notas) {'id': n.id, 'titulo': nomeDaNota(n), 'detalhe': _resumo(n)},
    ],
  };
}

/// "Hoje · 19:00 às 23:00 · Âmbar"
String detalheDoTrabalho(Item t, String hoje) {
  final d = dataDe(t.data), h = dataDe(hoje);
  final falta = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(h.year, h.month, h.day)).inDays;
  var dia = falta == 0 ? 'Hoje' : (falta == 1 ? 'Amanhã' : '${diasCurtos[d.weekday - 1]} ${diaMes(t.data)}');
  // Festa que vira a madrugada continua sendo um dia só; aqui é trabalho de vários dias.
  final f = dataDe(t.dataFim);
  final dias = DateTime.utc(f.year, f.month, f.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (dias > 1 || falta < 0) dia += ' a ${diaMes(t.dataFim)}';
  final fim = t.txt('fim');
  final horas = t.hora.isEmpty ? '' : (fim.isEmpty ? t.hora : '${t.hora} às $fim');
  return [dia, horas, t.txt('local')].where((e) => e.isNotEmpty).join(' · ');
}

/// O texto da nota (sem repetir a primeira linha quando ela já é o título).
String _resumo(Item n) {
  var t = n.txt('texto').trim();
  if (n.txt('nome').isEmpty) {
    final linhas = t.split('\n');
    if (linhas.first.trim() == nomeDaNota(n)) t = linhas.skip(1).join('\n').trim();
  }
  return t.length > 400 ? '${t.substring(0, 400)}…' : t;
}

bool get _temWidget => !kIsWeb && Platform.isAndroid;

Future<void> _guardar(Map<String, dynamic> conteudo) async {
  await HomeWidget.saveWidgetData<String>('conteudo', jsonEncode(conteudo));
  await HomeWidget.saveWidgetData<String>('atualizado', '${DateTime.now().millisecondsSinceEpoch}');
  await HomeWidget.updateWidget(androidName: 'WidgetAssistente');
}

CollectionReference<Map<String, dynamic>> _itensDe(User u) =>
    FirebaseFirestore.instance.collection('users').doc(u.uid).collection('items');

/// Grava as tarefas marcadas no widget. Elas ficam anotadas no aparelho até
/// chegar aqui, para não se perderem se o Android fechar o app no meio.
Future<void> _gravarMarcadas(User u) async {
  Future<Map<String, dynamic>> ler() async {
    final s = await HomeWidget.getWidgetData<String>('marcadas');
    return s == null ? {} : jsonDecode(s) as Map<String, dynamic>;
  }

  final marcadas = await ler();
  if (marcadas.isEmpty) return;
  await Future.wait([
    for (final e in marcadas.entries)
      // Sem internet o Firestore guarda e manda depois; não precisa esperar.
      _itensDe(u).doc(e.key).update({'feita': e.value}).timeout(const Duration(seconds: 6)).catchError((_) {}),
  ]);
  // Só tira as que não foram tocadas de novo nesse meio-tempo.
  final agora = await ler()
    ..removeWhere((k, v) => marcadas.containsKey(k) && marcadas[k] == v);
  await HomeWidget.saveWidgetData<String>('marcadas', jsonEncode(agora));
}

/// Roda sem abrir o app: grava uma tarefa marcada ou busca as novidades.
@pragma('vm:entry-point')
Future<void> widgetEmSegundoPlano(Uri? uri) async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('pt_BR');
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final u = await FirebaseAuth.instance.authStateChanges().first;
    if (u == null) return;
    await _gravarMarcadas(u);
    if (uri?.host == 'feita') return; // o widget já mostrou a marca
    final s = await _itensDe(u).where('t', whereIn: [Tipo.tarefa, Tipo.trabalho, Tipo.nota]).get();
    await _guardar(conteudoDoWidget(s.docs.map((e) => Item(e.id, e.data()))));
  } catch (e) {
    debugPrint('Widget: $e');
  }
}

/// Liga o app ao widget da tela inicial (só no Android).
class WidgetAndroid {
  static Timer? _espera;
  static String _ultimo = '';
  static StreamSubscription<Uri>? _toques;

  /// [aoTocar] recebe o que foi tocado no widget, com os dados já carregados.
  static Future<void> iniciar(void Function(Uri) aoTocar) async {
    if (!_temWidget) return;
    _toques?.cancel();
    _toques = HomeWidget.launches<Uri>((u) => u).listen((u) => _tocou(u, aoTocar), onError: (_) {});
    try {
      await HomeWidget.registerInteractivityCallback(widgetEmSegundoPlano);
      final u = FirebaseAuth.instance.currentUser;
      if (u != null) await _gravarMarcadas(u);
    } catch (e) {
      debugPrint('Widget: $e');
    }
    Dados.i.removeListener(_mudou);
    Dados.i.addListener(_mudou);
    _mudou();
  }

  static void parar() {
    _toques?.cancel();
    _toques = null;
    _espera?.cancel();
    Dados.i.removeListener(_mudou);
  }

  /// Saiu da conta: o widget não pode continuar mostrando os dados.
  static Future<void> limpar() async {
    parar();
    if (!_temWidget) return;
    _ultimo = '';
    try {
      await HomeWidget.saveWidgetData<String>('conteudo', null);
      await HomeWidget.saveWidgetData<String>('marcadas', null);
      await HomeWidget.updateWidget(androidName: 'WidgetAssistente');
    } catch (_) {}
  }

  static void _mudou() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 400), () async {
      if (Dados.i.carregando) return;
      final c = conteudoDoWidget([
        for (final t in [Tipo.tarefa, Tipo.trabalho, Tipo.nota]) ...Dados.i.doTipo(t),
      ]);
      final s = jsonEncode(c);
      if (s == _ultimo) return;
      _ultimo = s;
      try {
        await _guardar(c);
      } catch (_) {}
    });
  }

  static Future<void> _tocou(Uri u, void Function(Uri) aoTocar) async {
    // O Android pode repetir o último toque ao reabrir o app: cada toque vale uma vez.
    final n = u.queryParameters['n'];
    if (n == null || await HomeWidget.getWidgetData<String>('ultimo_toque') == n) return;
    await HomeWidget.saveWidgetData<String>('ultimo_toque', n);
    for (var i = 0; i < 50 && Dados.i.carregando; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    aoTocar(u);
  }
}
