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

  test('colar compras: parcela vira compra com a 1ª parcela na fatura certa', () {
    final nu = Item('nu', {'t': Tipo.cartao, 'titulo': 'Nubank', 'fecha': 25, 'vence': 1});
    final l = lerCompras(
      'Fatura 2026-12\n25/10/2026; Samsung; 117,22; 10/18\n02/11/2026; Atacadão; 239,75\n01/11/2026; Estorno; -68,26',
      nu,
    );
    expect(l.length, 3);
    final samsung = l[0].$2;
    expect(samsung['parcelas'], 18);
    expect(samsung['valor'], closeTo(117.22 * 18, 0.01));
    // 1ª parcela na fatura de 2026-03 → parcela 10 em 2026-12
    expect(faturaDaData(nu, DateTime.parse(samsung['data'])), '2026-03');
    expect(faturaDaData(nu, DateTime.parse(l[1].$2['data'])), '2026-12');
    expect(l[2].$2['valor'], -68.26);
  });

  test('apagar compras pega só as compras deste cartão', () {
    final itens = [
      Item('a', {'t': Tipo.compraCartao, 'cartao': 'nu'}),
      Item('b', {'t': Tipo.compraCartao, 'cartao': 'it'}),
      Item('s', {'t': Tipo.assinatura, 'cartao': 'nu'}),
      Item('fatura_nu_2026-12', {'t': Tipo.gastoPessoal, 'cartao': 'nu'}),
      Item('nu', {'t': Tipo.cartao}),
    ];
    expect(comprasDoCartao(c, itens).map((e) => e.id), ['a']);
  });

  test('limite usado: assinatura só conta depois de cobrada, parcela conta toda', () async {
    // Sem Firebase no teste: salvar guarda na memória e a parte da nuvem falha.
    Future<void> por(String id, Map<String, dynamic> d) async {
      try {
        await Dados.i.salvar(id, d);
      } catch (_) {}
    }

    final hojeD = DateTime.now();
    String dia(DateTime d) => d.toIso8601String().substring(0, 10);
    final amanha = DateTime(hojeD.year, hojeD.month, hojeD.day + 1);
    final nu = Item('lim', {'t': Tipo.cartao, 'titulo': 'Nu', 'fecha': 25, 'vence': 1});
    // Cobra amanhã: ainda não foi cobrada, então o limite fica zerado.
    await por('s1', {
      't': Tipo.assinatura,
      'titulo': 'Futura',
      'valor': 100,
      'dia': amanha.day,
      'cartao': 'lim',
      'desde': dia(amanha),
    });
    expect(totalFatura(nu, faturaDaData(nu, amanha)), 100);
    expect(limiteUsado(nu), 0);
    // Cobrada hoje: conta uma vez só, não os próximos 4 anos.
    await por('s2', {
      't': Tipo.assinatura,
      'titulo': 'De hoje',
      'valor': 30,
      'dia': hojeD.day,
      'cartao': 'lim',
      'desde': dia(hojeD),
    });
    expect(limiteUsado(nu), 30);
    await por('c1', {
      't': Tipo.compraCartao,
      'titulo': 'TV',
      'valor': 1200,
      'parcelas': 12,
      'data': dia(hojeD),
      'cartao': 'lim',
    });
    expect(limiteUsado(nu), closeTo(1230, 0.01));
  });

  test('limite usado: não conta parcelas de faturas de antes do cadastro', () async {
    final h = DateTime.now();
    final nu = Item('velho', {
      't': Tipo.cartao,
      'titulo': 'Nu',
      'fecha': 25,
      'vence': 1,
      'criado': h.millisecondsSinceEpoch,
    });
    final atual = faturaDaData(nu, DateTime(h.year, h.month, h.day));
    // Parcela 3/10 na fatura atual: 2 já foram pagas fora do app, faltam 8.
    for (final (id, d) in lerCompras('Fatura $atual\n01/01/2026; TV; 100,00; 3/10', nu)) {
      try {
        await Dados.i.salvar(id, d);
      } catch (_) {}
    }
    expect(totalFatura(nu, atual), closeTo(100, 0.01));
    expect(limiteUsado(nu), closeTo(800, 0.01));
  });
}
