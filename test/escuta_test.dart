import 'package:assistente_hugo/escuta.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late int ligou, desligou;
  final fins = <(String, String?)>[];
  Escuta nova() {
    ligou = desligou = 0;
    fins.clear();
    return Escuta(
      ligar: () async => ligou++,
      desligar: () async => desligou++,
      aoMudar: (_) {},
      aoTerminar: (t, e) => fins.add((t, e)),
    );
  }

  testWidgets('pausa entre os campos não corta: emenda os pedaços e só termina no silêncio', (t) async {
    final e = nova();
    await e.comecar();
    e.resultado('adicionar trabalho', fim: false);
    e.resultado('adicionar trabalho show', fim: true);
    e.parou();
    await t.pump(const Duration(seconds: 3));
    expect(ligou, greaterThanOrEqualTo(2));
    expect(fins, isEmpty);
    e.resultado('local Âmbar', fim: false);
    await t.pump(const Duration(seconds: 4));
    expect(fins, isEmpty);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 1));
    expect(fins, [('adicionar trabalho show local Âmbar', null)]);
    expect(e.ativa, false);
  });

  testWidgets('tocar em parar espera a última palavra e termina uma vez só', (t) async {
    final e = nova();
    await e.comecar();
    e.resultado('adicionar tarefa lavar', fim: false);
    await e.parar();
    e.resultado('adicionar tarefa lavar roupa', fim: true);
    e.parou();
    await t.pump(const Duration(seconds: 10));
    expect(fins, [('adicionar tarefa lavar roupa', null)]);
    expect(ligou, 1);
  });

  testWidgets('parou sem texto final: guarda o que já tinha e continua', (t) async {
    final e = nova();
    await e.comecar();
    e.resultado('adicionar mercado arroz', fim: false);
    e.parou();
    await t.pump(const Duration(milliseconds: 1300));
    expect(ligou, 2);
    e.resultado('feijão', fim: true);
    await e.parar();
    await t.pump(const Duration(seconds: 1));
    expect(fins, [('adicionar mercado arroz feijão', null)]);
  });

  testWidgets('ninguém falou, "não entendi" e erro de verdade', (t) async {
    var e = nova();
    await e.comecar();
    e.erro('error_no_match');
    await t.pump(const Duration(seconds: 1));
    expect(ligou, 2);
    await t.pump(const Duration(seconds: 9));
    await t.pump(const Duration(seconds: 1));
    expect(fins, [('', null)]);
    e = nova();
    await e.comecar();
    e.erro('error_network');
    expect(fins, [('', 'error_network')]);
    expect(desligou, 1);
  });

  testWidgets('tropeço ao religar não derruba; sem nada ouvido, diz qual foi', (t) async {
    var e = nova();
    await e.comecar();
    e.resultado('adicionar tarefa', fim: true);
    e.erro('error_request_cancelled');
    await t.pump(const Duration(seconds: 1));
    e.resultado('lavar roupa', fim: true);
    await e.parar();
    e.erro('error_network');
    await t.pump(const Duration(seconds: 1));
    expect(fins, [('adicionar tarefa lavar roupa', null)]);
    e = nova();
    await e.comecar();
    e.erro('error_unknown');
    await t.pump(const Duration(seconds: 9));
    await t.pump(const Duration(seconds: 1));
    expect(fins, [('', 'error_unknown')]);
  });
}
