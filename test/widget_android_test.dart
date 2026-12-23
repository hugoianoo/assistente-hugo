import 'package:assistente_hugo/dados.dart';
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

  test('notas visíveis, sem repetir o título no texto', () {
    final r = monta([
      Item('n2', {'t': 'nota', 'texto': 'comprar luz\ne tripé', 'nome': '', 'ordem': 2}),
      Item('n1', {'t': 'nota', 'texto': 'um\ndois', 'nome': 'Ideias', 'ordem': 1}),
      Item('n3', {'t': 'nota', 'texto': 'segredo', 'nome': '', 'ordem': 3, 'oculta': true}),
    ]);
    expect(r['notas'], [
      {'id': 'n1', 'titulo': 'Ideias', 'detalhe': 'um\ndois'},
      {'id': 'n2', 'titulo': 'comprar luz', 'detalhe': 'e tripé'},
    ]);
  });
}
