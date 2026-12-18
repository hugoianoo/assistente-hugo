import 'package:assistente_hugo/dados.dart';
import 'package:assistente_hugo/telas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Sexta, 18/12/2026. A semana começa na segunda, 14/12.
  final agora = DateTime(2026, 12, 18, 15);
  Item tarefa(
    String id, {
    String data = '',
    String hora = '',
    DateTime? criada,
    String semana = '',
    bool feita = false,
  }) => Item(id, {
    't': Tipo.tarefa,
    'titulo': id,
    'data': data,
    'hora': hora,
    'semana': semana,
    'feita': feita,
    if (criada != null) 'criado': criada.millisecondsSinceEpoch,
  });

  test('uma lista só, por dia, separada por semana', () {
    final r = listaDeTarefas([
      tarefa('entrega terça', data: '2026-12-22', criada: agora),
      tarefa('sem data de hoje', criada: agora, semana: '2026-12-14'),
      tarefa('sábado', data: '2026-12-19', criada: agora),
      tarefa('velha não feita', criada: DateTime(2026, 12, 8), semana: '2026-12-07'),
    ], agora: agora);
    expect(r.semanas.map((s) => s.map((t) => t.id).toList()), [
      ['velha não feita'],
      ['sem data de hoje', 'sábado'],
      ['entrega terça'],
    ]);
  });

  test('feita fica no lugar dela; só as de semanas passadas vêm à parte', () {
    final r = listaDeTarefas([
      tarefa('a', data: '2026-12-15', feita: true),
      tarefa('b', data: '2026-12-16'),
      tarefa('c', data: '2026-12-17', feita: true),
      tarefa('antiga', data: '2026-12-10', feita: true),
    ], agora: agora);
    expect(r.semanas.single.map((t) => t.id), ['a', 'b', 'c']);
    expect(r.antigasFeitas.single.id, 'antiga');
  });

  test('dia da tarefa: entrega, dia em que foi adicionada ou a semana escolhida', () {
    expect(diaDaTarefa(tarefa('x', data: '2026-12-30', criada: agora)), '2026-12-30');
    expect(diaDaTarefa(tarefa('x', criada: agora, semana: '2026-12-14')), '2026-12-18');
    expect(diaDaTarefa(tarefa('x', criada: agora, semana: '2026-12-21')), '2026-12-21');
    expect(diaDaTarefa(tarefa('x', semana: '2026-12-07')), '2026-12-07');
  });

  test('no mesmo dia, com horário vem antes', () {
    final r = listaDeTarefas([
      tarefa('sem', data: '2026-12-18'),
      tarefa('19h', data: '2026-12-18', hora: '19:00'),
      tarefa('9h', data: '2026-12-18', hora: '09:00'),
    ], agora: agora);
    expect(r.semanas.single.map((t) => t.id), ['9h', '19h', 'sem']);
  });
}
