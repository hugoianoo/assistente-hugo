import 'package:assistente_hugo/cartao.dart';
import 'package:assistente_hugo/dados.dart';
import 'package:assistente_hugo/duplicadas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final nu = Item('nu', {'t': Tipo.cartao, 'titulo': 'Nubank', 'fecha': 25, 'vence': 1});
  Map<String, dynamic> compra(String nome, double v, String data, [int parcelas = 1]) => {
    't': Tipo.compraCartao,
    'titulo': nome,
    'valor': v,
    'parcelas': parcelas,
    'data': data,
    'cartao': 'nu',
  };
  final netflix = Item('net', {
    't': Tipo.assinatura,
    'titulo': 'Netflix',
    'valor': 20.90,
    'dia': 6,
    'cartao': 'nu',
    'desde': '2026-12-08',
  });
  List<Repetida> achar(List<CompraNova> novas, {List<Item> compras = const [], List<Item> subs = const []}) =>
      acharRepetidas(nu, novas, compras: compras, assinaturas: subs);

  test('nomes parecidos', () {
    expect(nomeParecido('Netflix.com', 'Netflix'), true);
    expect(nomeParecido('Mercadolivre*Proavsto', 'Mercado Livre (Proavsto)'), true);
    expect(nomeParecido('Panificadora Pão', 'panificadora pao'), true);
    expect(nomeParecido('Uber', 'Netflix'), false);
  });

  test('assinatura: já vem marcada e nunca é apagada', () {
    final r = achar([('x', compra('Netflix.com', 20.90, '2026-12-06'))], subs: [netflix]);
    expect(r.single.assinatura, true);
    expect(aplicarEscolhas([r.single.nova], r).salvar, isEmpty);
    r.single.escolha = Manter.nova;
    expect(aplicarEscolhas([r.single.nova], r).apagar, isEmpty);
    r.single.escolha = Manter.duas;
    expect(aplicarEscolhas([r.single.nova], r).salvar.length, 1);
  });

  test('assinatura não conta antes do mês do cadastro', () {
    expect(achar([('x', compra('Netflix', 20.90, '2026-11-06'))], subs: [netflix]), isEmpty);
  });

  test('compra repetida: manter a nova apaga só a antiga', () {
    final antiga = Item('a', compra('Atacadão Dia a Dia', 239.75, '2026-12-02'));
    final novas = [('n', compra('Atacadao', 239.75, '2026-12-03')), ('m', compra('Atacadao', 50, '2026-12-03'))];
    final r = achar(novas, compras: [antiga]);
    expect(r.single.indice, 0);
    r.single.escolha = Manter.nova;
    final f = aplicarEscolhas(novas, r);
    expect(f.apagar, ['a']);
    expect(f.salvar.length, 2);
  });

  test('uma existente só casa com uma nova', () {
    final r = achar(
      [('n1', compra('Uber', 8.96, '2026-12-09')), ('n2', compra('Uber', 8.96, '2026-12-09'))],
      compras: [Item('a', compra('Uber', 8.96, '2026-12-09'))],
    );
    expect(r.length, 1);
  });

  test('parcelada da fatura seguinte é reconhecida; a mesma lista não pergunta', () {
    final dez = lerCompras('Fatura 2026-12\n25/10/2026; Samsung; 117,22; 10/18', nu);
    final jan = lerCompras('Fatura 2027-01\n25/11/2026; Samsung; 117,22; 11/18', nu);
    final tem = [for (final (id, d) in dez) Item(id, d)];
    expect(achar(jan, compras: tem).length, 1);
    expect(achar(dez, compras: tem), isEmpty);
  });

  test('duas linhas iguais na lista são duas compras', () {
    final l = lerCompras('Fatura 2026-12\n09/11/2026; Uber; 8,96\n09/11/2026; Uber; 8,96', nu);
    expect(l.map((e) => e.$1).toSet().length, 2);
  });

  testWidgets('tela: janela fina não estoura e a escolha vale', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final novas = [
      ('x', compra('Netflix.com', 20.90, '2026-12-06')),
      ('y', compra('Uber', 8.96, '2026-12-09')),
      ('z', compra('Posto', 70, '2026-12-09')),
    ];
    final r = achar(
      novas,
      subs: [netflix],
      compras: [Item('a', compra('Uber', 8.96, '2026-12-09')), Item('b', compra('Posto', 70, '2026-12-09'))],
    );
    expect(r.length, 3);
    await t.pumpWidget(MaterialApp(home: TelaRepetidas(r)));
    expect(find.text('Manter a da assinatura'), findsOneWidget);
    await t.tap(find.text('As novas'));
    await t.pump();
    expect(r.map((e) => e.escolha), [Manter.existente, Manter.nova, Manter.nova]);
    expect(t.takeException(), isNull);
  });
}
