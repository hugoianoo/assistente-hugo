import 'package:assistente_hugo/assinaturas.dart';
import 'package:assistente_hugo/dados.dart';
import 'package:flutter_test/flutter_test.dart';

Item _s(Map<String, dynamic> d) => Item('x', {'t': Tipo.assinatura, 'titulo': 'Netflix', ...d});

void main() {
  test('mensal: cobra todo mês no dia', () {
    final s = _s({'valor': 40, 'periodo': 'mensal', 'dia': 10});
    final c = cobrancasEntre(s, DateTime(2026, 12, 9), DateTime(2027, 2, 15));
    expect(c, [DateTime(2026, 12, 10), DateTime(2027, 1, 10), DateTime(2027, 2, 10)]);
    expect(porMes(s), 40);
    expect(porAno(s), 480);
  });

  test('dia 31 em fevereiro vira o último dia', () {
    final s = _s({'valor': 10, 'periodo': 'mensal', 'dia': 31});
    expect(cobrancasEntre(s, DateTime(2027, 2, 1), DateTime(2027, 2, 28)), [DateTime(2027, 2, 28)]);
  });

  test('anual: uma vez por ano e divide por 12', () {
    final s = _s({'valor': 120, 'periodo': 'anual', 'dia': 5, 'mes': 3});
    expect(proximaCobranca(s, DateTime(2026, 12, 9)), DateTime(2027, 3, 5));
    expect(porMes(s), 10);
    expect(porAno(s), 120);
  });

  test('próxima cobrança: hoje conta', () {
    final s = _s({'valor': 40, 'periodo': 'mensal', 'dia': 9});
    expect(proximaCobranca(s, DateTime(2026, 12, 9)), DateTime(2026, 12, 9));
  });
}
