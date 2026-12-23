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

import 'compras.dart' show secoesMercado;
import 'dados.dart';
import 'fala_widget.dart';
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
  final mercado = itens.where((e) => e.tipo == Tipo.mercado).toList()
    ..sort((a, b) => numero(a.d['criado']).compareTo(numero(b.d['criado'])));
  String secaoDe(Item e) => secoesMercado.contains(e.txt('cat')) ? e.txt('cat') : 'Outros';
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
      for (final n in notas) {'id': n.id, 'titulo': nomeDaNota(n), 'detalhe': _texto(n)},
    ],
    // Uma linha com o nome da seção e, embaixo, os itens dela.
    'mercado': [
      for (final s in secoesMercado)
        if (mercado.any((e) => secaoDe(e) == s)) ...[
          {'secao': s},
          for (final e in mercado)
            if (secaoDe(e) == s) {'id': e.id, 'titulo': e.titulo, 'detalhe': '', 'feita': e.d['feito'] == true},
        ],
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

String _texto(Item n) {
  final t = n.txt('texto').trimRight();
  return t.length > 6000 ? '${t.substring(0, 6000)}…' : t;
}

/// Tipos que aparecem no widget.
const _tipos = [Tipo.tarefa, Tipo.trabalho, Tipo.nota, Tipo.mercado];

bool get _temWidget => !kIsWeb && Platform.isAndroid;

Future<void> _guardar(Map<String, dynamic> conteudo) async {
  await HomeWidget.saveWidgetData<String>('conteudo', jsonEncode(conteudo));
  await HomeWidget.saveWidgetData<String>('atualizado', '${DateTime.now().millisecondsSinceEpoch}');
  await HomeWidget.updateWidget(androidName: 'WidgetAssistente');
}

CollectionReference<Map<String, dynamic>> _itensDe(User u) =>
    FirebaseFirestore.instance.collection('users').doc(u.uid).collection('items');

Future<Map<String, dynamic>> _lerPendentes(String chave) async {
  final s = await HomeWidget.getWidgetData<String>(chave);
  return s == null ? {} : jsonDecode(s) as Map<String, dynamic>;
}

/// Tira da lista de pendentes só o que já foi feito e não mudou nesse meio-tempo.
Future<void> _tirarPendentes(String chave, Map<String, dynamic> feitos) async {
  final agora = await _lerPendentes(chave)
    ..removeWhere((k, v) => feitos.containsKey(k) && jsonEncode(feitos[k]) == jsonEncode(v));
  await HomeWidget.saveWidgetData<String>(chave, jsonEncode(agora));
}

/// Sem internet o Firestore guarda no aparelho e manda depois; não precisa esperar.
Future<void> _semEsperar(Future<void> f) => f.timeout(const Duration(seconds: 6)).catchError((_) {});

/// Grava o que foi marcado no widget (tarefas e mercado). Fica anotado no aparelho
/// até chegar aqui, para não se perder se o Android fechar o app no meio.
Future<void> _gravarMarcadas(User u) async {
  final marcadas = await _lerPendentes('marcadas');
  if (marcadas.isEmpty) return;
  await Future.wait([
    for (final e in marcadas.entries)
      _semEsperar(
        _itensDe(u).doc(e.key).update(switch (e.value) {
          {'campo': final String campo, 'v': final bool v} => {campo: v},
          final v => {'feita': v == true},
        }),
      ),
  ]);
  await _tirarPendentes('marcadas', marcadas);
}

/// Grava o que foi falado no microfone do widget e responde para a telinha dele.
Future<void> _gravarFaladas(User u) async {
  final faladas = await _lerPendentes('faladas');
  for (final e in faladas.entries) {
    final aba = '${e.value['aba']}';
    var r = <String, dynamic>{'id': e.key};
    try {
      final quando = DateTime.fromMillisecondsSinceEpoch(numero(e.value['quando']).toInt());
      final f = lerFala(aba, '${e.value['texto']}', e.key, agora: quando);
      if (f.falta != null) {
        r = {...r, 'falta': f.falta};
      } else {
        // Primeiro entrega ao Firestore (que já guarda no aparelho), depois confere choques.
        final gravando = Future.wait([for (final (id, d) in f.itens) _semEsperar(_itensDe(u).doc(id).set(d))]);
        final (id, d) = f.itens.first;
        var detalhe = f.detalhe;
        if (f.tipo == Tipo.trabalho) {
          detalhe = detalheDoTrabalho(Item(id, d), hoje());
          detalhe += await _choqueFalado(u, Item(id, d));
        } else if (f.tipo == Tipo.tarefa) {
          detalhe = quandoDaTarefa(Item(id, d));
        }
        await gravando;
        r = {...r, 'titulo': f.titulo, 'detalhe': detalhe, if (f.tipo == Tipo.nota) 'nota': id};
      }
    } catch (erro) {
      debugPrint('Widget: $erro');
      r = {...r, 'falta': 'Não consegui entender.'};
    }
    await _tirarPendentes('faladas', {e.key: e.value});
    await HomeWidget.saveWidgetData<String>('resposta', jsonEncode(r));
  }
}

/// Avisa se o trabalho falado bate com outro horário.
Future<String> _choqueFalado(User u, Item j) async {
  try {
    final s = await _itensDe(u)
        .where('t', whereIn: [Tipo.trabalho, Tipo.compromisso])
        .get()
        .timeout(const Duration(seconds: 5));
    final (nivel, com) = Dados.choqueEntre(j, s.docs.map((e) => Item(e.id, e.data())));
    return nivel == 0 ? '' : '\n⚠ Bate com: ${com.map((e) => e.titulo).join(', ')}';
  } catch (_) {
    return '';
  }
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
    await _gravarFaladas(u);
    if (uri?.host == 'feita') return; // o widget já mostrou a marca
    final s = await _itensDe(u).where('t', whereIn: _tipos).get();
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
      if (u != null) {
        await _gravarMarcadas(u);
        await _gravarFaladas(u);
      }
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
      await HomeWidget.saveWidgetData<String>('faladas', null);
      await HomeWidget.updateWidget(androidName: 'WidgetAssistente');
    } catch (_) {}
  }

  static void _mudou() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 400), () async {
      if (Dados.i.carregando) return;
      final c = conteudoDoWidget([for (final t in _tipos) ...Dados.i.doTipo(t)]);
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
