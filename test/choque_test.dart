import 'package:assistente_hugo/dados.dart';
import 'package:flutter_test/flutter_test.dart';

Item job(String id, String data, String ini, String fim, {String? dataFim}) =>
    Item(id, {'t': Tipo.trabalho, 'titulo': id, 'data': data, 'inicio': ini, 'fim': fim, 'dataFim': ?dataFim});
Item ev(String id, String data, String hora) => Item(id, {'t': Tipo.compromisso, 'titulo': id, 'data': data, 'hora': hora});

void main() {
  test('trabalho com trabalho no mesmo horário: vermelho', () {
    final a = job('A', '2026-12-08', '10:00', '17:00'), b = job('B', '2026-12-08', '15:00', '18:00');
    expect(Dados.choqueEntre(a, [a, b]).$1, 2);
  });
  test('menos de 1 hora entre trabalhos: vermelho', () {
    final a = job('A', '2026-12-08', '10:00', '17:00'), b = job('B', '2026-12-08', '17:30', '20:00');
    expect(Dados.choqueEntre(b, [a, b]).$1, 2);
  });
  test('1 hora ou mais entre trabalhos: sem alerta', () {
    final a = job('A', '2026-12-08', '10:00', '17:00'), b = job('B', '2026-12-08', '18:00', '20:00');
    expect(Dados.choqueEntre(b, [a, b]).$1, 0);
  });
  test('compromisso pessoal com trabalho: amarelo', () {
    final a = job('A', '2026-12-08', '22:00', '17:00', dataFim: '2026-12-09'), c = ev('Cabelo', '2026-12-09', '10:00');
    expect(Dados.choqueEntre(c, [a, c]).$1, 1);
    expect(Dados.choqueEntre(a, [a, c]).$1, 1);
  });
  test('pessoal com pessoal: sem alerta', () {
    final c = ev('Cabelo', '2026-12-09', '10:00'), d = ev('Dentista', '2026-12-09', '10:30');
    expect(Dados.choqueEntre(c, [c, d]).$1, 0);
  });
}
