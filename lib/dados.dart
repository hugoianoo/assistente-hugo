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
  static const nota = 'nota';
  static const mercado = 'mkt';
  static const desejo = 'wish';
  static const assinatura = 'sub';
  static const conta = 'bill';
  static const cartao = 'card';
  static const compraCartao = 'ccp';
  static const freelancer = 'frl';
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
    _sub = c
        .snapshots(includeMetadataChanges: true)
        .listen(
          (s) {
            _itens
              ..clear()
              ..addEntries(s.docs.map((e) => MapEntry(e.id, Item(e.id, e.data()))));
            carregando = false;
            offline = s.metadata.isFromCache;
            notifyListeners();
          },
          onError: (_) {
            carregando = false;
            offline = true;
            notifyListeners();
          },
        );
  }

  void parar() {
    _sub?.cancel();
    _sub = null;
    _itens.clear();
  }

  List<Item> doTipo(String t) => _itens.values.where((e) => e.tipo == t).toList();
  Item? pegar(String id) => _itens[id];

  static String novoId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36) + Random().nextInt(1 << 30).toRadixString(36);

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

  /// Apaga vários de uma vez (em lotes; o limite do Firestore é 500 por lote).
  Future<void> apagarVarios(List<String> ids) async {
    final c = _col;
    ids.forEach(_itens.remove);
    notifyListeners();
    if (c == null) return;
    for (var i = 0; i < ids.length; i += 400) {
      final lote = FirebaseFirestore.instance.batch();
      for (final id in ids.skip(i).take(400)) {
        lote.delete(c.doc(id));
      }
      await lote.commit();
    }
  }

  // ---------- contas ----------
  ResumoTrabalho trabalhoDoMes(String mes) {
    final js = doTipo(Tipo.trabalho).where((j) => j.data.startsWith(mes)).toList()..sort(porData);
    final gs = doTipo(Tipo.gastoTrabalho).where((g) => g.data.startsWith(mes)).toList()..sort(porData);
    final rec = js.fold<double>(0, (s, j) => s + j.valor('cobrado'));
    final fr = js.fold<double>(0, (s, j) => s + j.valor('freela'));
    final ga = gs.fold<double>(0, (s, g) => s + g.valor('valor'));
    return ResumoTrabalho(js, gs, rec, fr, ga);
  }

  // ---------- choques de horário ----------
  /// Início e fim de um compromisso ou trabalho, para ver se bate com outro.
  /// Sem hora: o dia inteiro. Com hora de início e sem hora de fim: 1 hora.
  static (DateTime, DateTime) periodo(Item e) {
    DateTime quando(String dia, String hora, {bool fimDoDia = false}) {
      final d = dataDe(dia);
      final p = hora.split(':');
      if (hora.isEmpty || p.length < 2) return fimDoDia ? DateTime(d.year, d.month, d.day + 1) : d;
      return DateTime(d.year, d.month, d.day, int.tryParse(p[0]) ?? 0, int.tryParse(p[1]) ?? 0);
    }

    final ini = quando(e.data, e.hora);
    final fimHora = e.txt('fim');
    var fim = fimHora.isNotEmpty
        ? quando(e.dataFim, fimHora)
        : (e.hora.isNotEmpty && e.dataFim == e.data
              ? ini.add(const Duration(hours: 1))
              : quando(e.dataFim, '', fimDoDia: true));
    if (!fim.isAfter(ini)) fim = ini.add(const Duration(hours: 1));
    return (ini, fim);
  }

  /// Nível de choque mais alto entre os itens de um dia.
  int choqueDoDia(List<Item> doDia) => doDia.fold(0, (m, e) {
    final n = choque(e).$1;
    return n > m ? n : m;
  });

  /// Choque de um item: 0 = nenhum, 1 = amarelo (pessoal × trabalho), 2 = vermelho (trabalho × trabalho).
  /// Também devolve com o que ele bate.
  (int, List<Item>) choque(Item e) => choqueEntre(e, [...doTipo(Tipo.trabalho), ...doTipo(Tipo.compromisso)]);

  static (int, List<Item>) choqueEntre(Item e, Iterable<Item> todos) {
    if (e.tipo != Tipo.trabalho && e.tipo != Tipo.compromisso) return (0, const []);
    final (a1, a2) = periodo(e);
    var nivel = 0;
    final com = <Item>[];
    for (final o in todos) {
      if (o.tipo != Tipo.trabalho && o.tipo != Tipo.compromisso) continue;
      if (o.id == e.id) continue;
      if (e.tipo != Tipo.trabalho && o.tipo != Tipo.trabalho) continue; // pessoal × pessoal não conta
      final (b1, b2) = periodo(o);
      // bate no horário ou fica com menos de 1 hora entre um e outro
      const folga = Duration(hours: 1);
      if (a1.isBefore(b2.add(folga)) && b1.isBefore(a2.add(folga))) {
        com.add(o);
        final n = e.tipo == Tipo.trabalho && o.tipo == Tipo.trabalho ? 2 : 1;
        if (n > nivel) nivel = n;
      }
    }
    return (nivel, com);
  }

  static int porData(Item a, Item b) => (a.data + a.hora).compareTo(b.data + b.hora);
}

class ResumoTrabalho {
  final List<Item> trabalhos, gastos;
  final double recebido, freelas, gastosDia;
  ResumoTrabalho(this.trabalhos, this.gastos, this.recebido, this.freelas, this.gastosDia);
  double get lucro => recebido - freelas - gastosDia;
}
