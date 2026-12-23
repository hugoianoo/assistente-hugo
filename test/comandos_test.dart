import 'package:assistente_hugo/comandos.dart';
import 'package:assistente_hugo/dados.dart';
import 'package:assistente_hugo/voz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Quarta-feira, 23/12/2026.
  final agora = DateTime(2026, 12, 23, 15);
  Comando? e(String s) => entenderComando(s, agora: agora, cartoes: {'nu': 'Nubank', 'it': 'Itaú'});
  void confere(String frase, String tipo, Map<String, Object> campos) {
    final c = e(frase);
    expect(c?.tipo, tipo, reason: frase);
    campos.forEach((k, v) => expect(c!.campos[k], v, reason: '$frase → $k'));
  }

  test('trabalho: nome e cada campo pelo nome, com e sem vírgulas', () {
    const campos = {
      'titulo': 'Aniversário da Júlia',
      'local': 'Âmbar',
      'data': '2026-12-25',
      'inicio': '19:00',
      'fim': '23:00',
      'entrega': '2026-12-30',
      'cobrado': 800.0,
    };
    const f =
        'Adicionar trabalho aniversário da Júlia, local Âmbar, data dia 25 de dezembro, horário de início 19 horas, horário de término 23 horas, data de entrega dia 30, quanto cobrei 800';
    confere(f, Tipo.trabalho, campos);
    confere(f.replaceAll(',', ''), Tipo.trabalho, campos);
    confere('$f reais.', Tipo.trabalho, campos);
    // outra ordem
    confere(
      'adicionar trabalho aniversário da Júlia quanto cobrei R\$ 800 data de entrega 30 de dezembro horário de término 11 da noite horário de início 7 da noite data 25/12 local Âmbar',
      Tipo.trabalho,
      campos,
    );
  });

  test('trabalho: frase corrida e nome vazio', () {
    confere('adicionar trabalho aniversário da Júlia sábado às 15, no Lago Sul, cobrar 800', Tipo.trabalho, {
      'titulo': 'Aniversário da Júlia',
      'local': 'Lago Sul',
      'data': '2026-12-26',
      'inicio': '15:00',
      'cobrado': 800.0,
    });
    confere('Adicionar trabalho', Tipo.trabalho, {'titulo': '', 'local': '', 'inicio': '', 'data': '2026-12-23'});
    confere('adicionar trabalho show do Pedro local Âmbar sábado às 21h30', Tipo.trabalho, {
      'titulo': 'Show do Pedro',
      'local': 'Âmbar',
      'data': '2026-12-26',
      'inicio': '21:30',
    });
    confere('adicionar trabalho sábado casamento da Ana', Tipo.trabalho, {'titulo': 'Casamento da Ana'});
    confere('trabalho de filmagem de casamento dia 27', Tipo.trabalho, {'titulo': 'Filmagem de casamento'});
  });

  test('trabalho: entrega sem mês cai depois do trabalho; freela e observação', () {
    confere(
      'adicionar trabalho batizado data 28 de dezembro data de entrega dia 5 horário de entrega 18 horas quanto pago de freelancer 200 observações levar o drone',
      Tipo.trabalho,
      {'entrega': '2027-01-05', 'entregaHora': '18:00', 'freela': 200.0, 'obs': 'Levar o drone', 'titulo': 'Batizado'},
    );
  });

  test('financeiro, meus gastos e recebimento', () {
    confere('adicionar no financeiro gasolina 80 reais', Tipo.gastoTrabalho, {'desc': 'Gasolina', 'valor': 80.0});
    confere('adicionar financeiro do trabalho pilhas valor 35,50 data ontem', Tipo.gastoTrabalho, {
      'desc': 'Pilhas',
      'valor': 35.5,
      'data': '2026-12-22',
    });
    confere('adicionar meus gastos pizza 60 reais ontem', Tipo.gastoPessoal, {
      'desc': 'Pizza',
      'valor': 60.0,
      'cat': 'Comida',
      'data': '2026-12-22',
    });
    confere('adicionar recebimento venda da câmera valor 2 mil e 500', Tipo.recebimento, {
      'desc': 'Venda da câmera',
      'valor': 2500.0,
    });
  });

  test('assinatura e gasto recorrente', () {
    confere('adicionar assinatura Netflix 20,90 dia 6', Tipo.assinatura, {
      'titulo': 'Netflix',
      'valor': 20.9,
      'dia': 6,
      'periodo': 'mensal',
    });
    confere('adicionar assinatura Adobe anual valor 600 reais dia da cobrança 31 de março', Tipo.assinatura, {
      'titulo': 'Adobe',
      'valor': 600.0,
      'dia': 31,
      'mes': 3,
      'periodo': 'anual',
    });
    confere('adicionar gasto recorrente aluguel 1.500 vencimento dia 10', Tipo.conta, {
      'titulo': 'Aluguel',
      'valor': 1500.0,
      'dia': 10,
    });
  });

  test('cartão de crédito', () {
    confere('adicionar cartão de crédito tênis 300 em 3 vezes', Tipo.compraCartao, {
      'titulo': 'Tênis',
      'valor': 300.0,
      'parcelas': 3,
    });
    confere('adicionar cartão de crédito Itaú mochila 4x de 50 reais', Tipo.compraCartao, {
      'titulo': 'Mochila',
      'valor': 200.0,
      'parcelas': 4,
      'cartao': 'it',
    });
    confere('adicionar no cartão jantar valor 120 data ontem', Tipo.compraCartao, {
      'titulo': 'Jantar',
      'valor': 120.0,
      'parcelas': 1,
      'data': '2026-12-22',
    });
  });

  test('mercado, desejos, tarefa e agenda', () {
    confere('adicionar mercado arroz, feijão e leite', Tipo.mercado, {'texto': 'arroz, feijão e leite'});
    confere('adicionar lista de desejos lente nova 3 mil', Tipo.desejo, {'titulo': 'Lente nova', 'valor': 3000.0});
    confere('adicionar tarefa criar logo do Rick data de entrega sexta', Tipo.tarefa, {
      'titulo': 'Criar logo do Rick',
      'data': '2026-12-25',
    });
    confere('adicionar tarefa comprar 2 cabos', Tipo.tarefa, {'titulo': 'Comprar 2 cabos', 'data': '2026-12-23'});
    confere('adicionar na agenda dentista data 28 de dezembro horário 10', Tipo.compromisso, {
      'titulo': 'Dentista',
      'data': '2026-12-28',
      'hora': '10:00',
    });
  });

  test('sem comando fixo, vale o entendimento livre', () {
    for (final f in ['marcar dentista amanhã às 3 da tarde', 'gastei 250 no mercado', 'editar vídeo da Ana']) {
      expect(e(f), isNull, reason: f);
    }
  });

  test('horário de início e término falados juntos', () {
    for (final h in [
      '7 às 19 horas',
      'de 7 às 19 horas',
      'das 7 às 19',
      '07 horas da manhã até às 19 horas da noite',
      '7 horas às 19 horas',
      'de 7 a 19',
      'entre 7 e 19 horas',
      'das 7:00 às 19:00',
      'das sete às 19 horas',
    ]) {
      confere('Adicionar trabalho EPP dia 13 de fevereiro horário $h valor cobrado 1.333,34 centavos', Tipo.trabalho, {
        'titulo': 'EPP',
        'data': '2027-02-13',
        'inicio': '07:00',
        'fim': '19:00',
        'cobrado': 1333.34,
      });
    }
    confere('adicionar trabalho EPP horário de início 7 e 30', Tipo.trabalho, {'inicio': '07:30', 'fim': ''});
  });
}
