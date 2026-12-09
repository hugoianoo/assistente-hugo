import 'package:assistente_hugo/cartao.dart';
import 'package:assistente_hugo/dados.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Fecha dia 3, vence dia 10.
  final c = Item('nu', {'t': Tipo.cartao, 'titulo': 'Nubank', 'fecha': 3, 'vence': 10});
  // Fecha dia 28, vence dia 5 (vence no mês seguinte).
  final c2 = Item('it', {'t': Tipo.cartao, 'titulo': 'Itaú', 'fecha': 28, 'vence': 5});

  test('compra antes do fechamento cai na fatura do mês', () {
    expect(faturaDaData(c, DateTime(2026, 12, 2)), '2026-12');
  });
  test('compra no dia do fechamento ou depois vai para a próxima', () {
    expect(faturaDaData(c, DateTime(2026, 12, 3)), '2027-01');
    expect(faturaDaData(c, DateTime(2026, 12, 20)), '2027-01');
  });
  test('cartão que vence no mês seguinte ao fechamento', () {
    expect(fechamentoFatura(c2, '2027-01'), DateTime(2026, 12, 28));
    expect(faturaDaData(c2, DateTime(2026, 12, 20)), '2027-01');
    expect(faturaDaData(c2, DateTime(2026, 12, 29)), '2027-02');
  });
}
