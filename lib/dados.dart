import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'tema.dart';

/// Tipos de registro guardados no Firebase.
class Tipo {
  static const compromisso = 'ev';
  static const tarefa = 'task';
  static const trabalho = 'job';
  static const gastoTrabalho = 'wexp';
  static const gastoPessoal = 'pexp';
  static const recebimento = 'pinc';
}

/// Um registro qualquer: compromisso, tarefa, trabalho, gasto ou recebimento.
class Item {
  final String id;
  final Map<String, dynamic> d;
  Item(this.id, this.d);

  String get tipo => d['t'] as String? ?? '';
  String get titulo => (d['titulo'] ?? d['desc'] ?? '').toString();
  String get data => (d['data'] ?? '').toString();
  String get hora => (d['hora'] ?? d['inicio'] ?? '').toString();
  String txt(String k) => (d[k] ?? '').toString();
  double valor(String k) => numero(d[k]);
  bool get feita => d['feita'] == true;

  /// Último dia do trabalho (igual ao primeiro quando é num dia só).
  String get dataFim {
    final f = (d['dataFim'] ?? '').toString();
    return f.compareTo(data) > 0 ? f : data;
  }

  /// O trabalho ocupa esse dia? (do dia de início até o dia de término)
  bool ocupa(String dia) => data.compareTo(dia) <= 0 && dataFim.compareTo(dia) >= 0;
}

/// Guarda os dados de cada pessoa em users/{uid}/items no Firestore.
/// O Firestore mantém uma cópia no aparelho, então funciona sem internet
/// e sincroniza sozinho quando a conexão volta.
class Dados extends ChangeNotifier {
  Dados._();
  static final Dados i = Dados._();

  final Map<String, Item> _itens = {};
  StreamSubscription? _sub;
  bool carregando = true;
  bool offline = false;

  CollectionReference<Map<String, dynamic>>? get _col {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection('items');
  }

  void iniciar() {
    _sub?.cancel();
    _itens.clear();
    carregando = true;
    final c = _col;
    if (c == null) return;
    _sub = c.snapshots(includeMetadataChanges: true).listen((s) {
      _itens
        ..clear()
        ..addEntries(s.docs.map((e) => MapEntry(e.id, Item(e.id, e.data()))));
      carregando = false;
      offline = s.metadata.isFromCache;
      notifyListeners();
    }, onError: (_) {
      carregando = false;
      offline = true;
      notifyListeners();
    });
  }

  void parar() {
    _sub?.cancel();
    _sub = null;
    _itens.clear();
  }

  List<Item> doTipo(String t) => _itens.values.where((e) => e.tipo == t).toList();
  Item? pegar(String id) => _itens[id];

  static String novoId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      Random().nextInt(1 << 30).toRadixString(36);

  Future<void> salvar(String? id, Map<String, dynamic> d) async {
    id ??= novoId();
    _itens[id] = Item(id, d);
    notifyListeners();
    await _col?.doc(id).set(d);
  }

  Future<Map<String, dynamic>?> apagar(String id) async {
    final antigo = _itens.remove(id)?.d;
    notifyListeners();
    await _col?.doc(id).delete();
    return antigo;
  }

  // ---------- contas ----------
  ResumoTrabalho trabalhoDoMes(String mes) {
    final js = doTipo(Tipo.trabalho).where((j) => j.data.startsWith(mes)).toList()
      ..sort(porData);
    final gs = doTipo(Tipo.gastoTrabalho).where((g) => g.data.startsWith(mes)).toList()
      ..sort(porData);
    final rec = js.fold<double>(0, (s, j) => s + j.valor('cobrado'));
    final fr = js.fold<double>(0, (s, j) => s + j.valor('freela'));
    final ga = gs.fold<double>(0, (s, g) => s + g.valor('valor'));
    return ResumoTrabalho(js, gs, rec, fr, ga);
  }

  static int porData(Item a, Item b) => (a.data + a.hora).compareTo(b.data + b.hora);
}

class ResumoTrabalho {
  final List<Item> trabalhos, gastos;
  final double recebido, freelas, gastosDia;
  ResumoTrabalho(this.trabalhos, this.gastos, this.recebido, this.freelas, this.gastosDia);
  double get lucro => recebido - freelas - gastosDia;
}
