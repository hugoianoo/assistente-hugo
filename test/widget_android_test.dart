import 'package:assistente_hugo/dados.dart';
import 'package:assistente_hugo/fala_widget.dart';
import 'package:assistente_hugo/widget_android.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final agora = DateTime(2026, 12, 23, 15); // quarta
  Map<String, dynamic> monta(List<Item> l) => conteudoDoWidget(l, agora: agora);
  List titulos(Object? l) => [for (final e in l as List) e['titulo']];

  test('tarefas na mesma ordem do app, com espaço entre as semanas', () {
    final r = monta([
      Item('b', {'t': 'task', 'titulo': 'Semana que vem', 'data': '2026-12-29', 'feita': false}),
      Item('a', {'t': 'task', 'titulo': 'Hoje', 'data': '2026-12-23', 'hora': '19:00', 'feita': true}),
    ]);
    expect(titulos(r['tarefas']), ['Hoje', 'Semana que vem']);
    expect(r['tarefas'][0], {'id': 'a', 'titulo': 'Hoje', 'detalhe': 'Qua 23/12 · 19:00', 'feita': true});
    expect(r['tarefas'][1]['espaco'], true);
  });

  test('trabalhos de hoje em diante, sem os que já passaram', () {
    final r = monta([
      Item('1', {'t': 'job', 'titulo': 'Passou', 'data': '2026-12-20'}),
      Item('4', {'t': 'job', 'titulo': 'Vários dias', 'data': '2026-12-22', 'dataFim': '2026-12-24'}),
      Item('3', {
        't': 'job', 'titulo': 'Festa', 'data': '2026-12-24', 'dataFim': '2026-12-25', //
        'inicio': '19:00', 'fim': '02:00', 'local': 'Âmbar',
      }),
      Item('2', {'t': 'job', 'titulo': 'Agora', 'data': '2026-12-23', 'inicio': '16:00'}),
      Item('5', {'t': 'ev', 'titulo': 'Dentista', 'data': '2026-12-24'}),
    ]);
    expect(titulos(r['trabalhos']), ['Vários dias', 'Agora', 'Festa']);
    expect(r['trabalhos'][0]['detalhe'], 'Ter 22/12 a 24/12');
    expect(r['trabalhos'][1]['detalhe'], 'Hoje · 16:00');
    expect(r['trabalhos'][2]['detalhe'], 'Amanhã · 19:00 às 02:00 · Âmbar');
  });

  test('notas visíveis, com o texto inteiro', () {
    final r = monta([
      Item('n2', {'t': 'nota', 'texto': 'comprar luz\ne tripé', 'nome': '', 'ordem': 2}),
      Item('n1', {'t': 'nota', 'texto': 'um\ndois', 'nome': 'Ideias', 'ordem': 1}),
      Item('n3', {'t': 'nota', 'texto': 'segredo', 'nome': '', 'ordem': 3, 'oculta': true}),
    ]);
    expect(r['notas'], [
      {'id': 'n1', 'titulo': 'Ideias', 'detalhe': 'um\ndois'},
      {'id': 'n2', 'titulo': 'comprar luz', 'detalhe': 'comprar luz\ne tripé'},
    ]);
  });

  test('mercado por seção, com os comprados no lugar', () {
    final r = monta([
      Item('1', {'t': 'mkt', 'titulo': 'Detergente', 'cat': 'Limpeza', 'feito': false, 'criado': 1}),
      Item('2', {'t': 'mkt', 'titulo': 'Arroz', 'cat': 'Comida', 'feito': true, 'criado': 2}),
      Item('3', {'t': 'mkt', 'titulo': 'Coisa', 'cat': 'x', 'feito': false, 'criado': 3}),
    ]);
    expect(
      [for (final e in r['mercado']) e['secao'] ?? '${e['titulo']} ${e['feita']}'],
      [
        'Comida', 'Arroz true', 'Limpeza', 'Detergente false', 'Outros', 'Coisa false', //
      ],
    );
  });

  group('microfone: só adiciona na aba aberta', () {
    Fala f(String aba, String s) => lerFala(aba, s, 'x', agora: agora);

    test('trabalho, com e sem dizer o comando, já com a entrega', () {
      for (final antes in ['', 'adicionar ', 'adicionar trabalho ']) {
        final r = f(
          'trabalhos',
          '${antes}aniversário da Júlia, local Âmbar, data 25 de dezembro, horário de início 19, horário de término 2 da manhã, data de entrega dia 30, quanto cobrei 800',
        );
        expect(r.falta, null);
        expect(r.itens.map((e) => e.$1), ['x', 'entrega_x']);
        final d = r.itens.first.$2;
        expect(d['t'], 'job');
        expect(d['titulo'], 'Aniversário da Júlia');
        expect(d['data'], '2026-12-25');
        expect(d['dataFim'], '2026-12-26'); // vira a madrugada
        expect(d['cobrado'], 800);
        expect(r.itens.last.$2['data'], '2026-12-30');
        expect(r.itens.last.$2['trabalho'], 'x');
      }
    });

    test('trabalho sem dia ou sem nome não é gravado', () {
      expect(f('trabalhos', 'casamento da Ana às 15').falta, 'Faltou o dia do trabalho.');
      expect(f('trabalhos', 'casamento da Ana data de entrega dia 30').falta, 'Faltou o dia do trabalho.');
      expect(f('trabalhos', 'casamento da Ana data 27').falta, null);
      expect(f('trabalhos', 'adicionar trabalho').falta, 'Faltou o nome e o dia do trabalho.');
      expect(f('trabalhos', 'casamento da Ana hoje às 19').itens.first.$2['data'], '2026-12-23');
    });

    test('na aba Tarefas tudo vira tarefa', () {
      final r = f('tarefas', 'trabalho da faculdade amanhã');
      expect(r.itens.single.$2['t'], 'task');
      expect(r.itens.single.$2['titulo'], 'Trabalho da faculdade');
      expect(r.itens.single.$2['data'], '2026-12-24');
      expect(r.itens.single.$2['feita'], false);
      expect(f('tarefas', 'adicionar tarefa lavar o carro').titulo, 'Lavar o carro');
      expect(f('tarefas', 'marcar dentista').titulo, 'Marcar dentista');
    });

    test('nota e mercado', () {
      expect(
        f('notas', 'adicionar nota ideia de vídeo no parque').itens.single.$2['texto'],
        'Ideia de vídeo no parque',
      );
      expect(f('notas', 'adicionar trabalho sábado').itens.single.$2['t'], 'nota');
      for (final s in [
        'arroz, feijão e detergente',
        'adicionar mercado arroz, feijão e detergente',
        'adicionar arroz, feijão e detergente',
      ]) {
        final r = f('mercado', s);
        expect(r.itens.map((e) => e.$2['titulo']), ['Arroz', 'Feijão', 'Detergente'], reason: s);
        expect(r.itens.map((e) => e.$1), ['x_0', 'x_1', 'x_2']);
        expect(r.itens.last.$2['cat'], 'Limpeza');
      }
    });
  });
}
