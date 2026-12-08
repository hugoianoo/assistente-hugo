import 'package:assistente_hugo/compras.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('separa sozinho por categoria', () {
    expect(categoriaMercado('Detergente'), 'Limpeza');
    expect(categoriaMercado('tomates'), 'Hortifrúti');
    expect(categoriaMercado('Limões'), 'Hortifrúti');
    expect(categoriaMercado('arroz'), 'Comida');
    expect(categoriaMercado('Água sanitária'), 'Limpeza');
    expect(categoriaMercado('água de coco'), 'Bebidas');
    expect(categoriaMercado('Papel higiênico'), 'Higiene');
    expect(categoriaMercado('peito de frango'), 'Carnes e frios');
    expect(categoriaMercado('leite condensado'), 'Comida');
    expect(categoriaMercado('pilha'), 'Outros');
  });

  test('separa vários itens', () {
    expect(separarItens('arroz, feijão e detergente'), ['Arroz', 'Feijão', 'Detergente']);
  });

  test('entende pedido de mercado', () {
    expect(pedidoDeMercado('coloca na lista do mercado arroz e feijão'), 'arroz e feijão');
    expect(pedidoDeMercado('adiciona tomate na lista de mercado'), 'tomate');
    expect(pedidoDeMercado('cortar o cabelo quarta às 10h'), isNull);
  });
}
