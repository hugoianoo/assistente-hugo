import 'package:assistente_hugo/dados.dart';
import 'package:assistente_hugo/voz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Segunda-feira, 7 de dezembro de 2026, 15h
  final agora = DateTime(2026, 12, 7, 15);
  Comando e(String s) => entender(s, agora: agora);

  test('compromisso com dia da semana e hora', () {
    final c = e('Assistente, coloque na agenda cortar o cabelo quarta-feira às 10 da manhã.');
    expect(c.tipo, Tipo.compromisso);
    expect(c.campos['titulo'], 'Cortar o cabelo');
    expect(c.campos['data'], '2026-12-09');
    expect(c.campos['hora'], '10:00');
  });

  test('compromisso amanhã à tarde', () {
    final c = e('marcar dentista amanhã às 3 da tarde');
    expect(c.tipo, Tipo.compromisso);
    expect(c.campos['titulo'], 'Dentista');
    expect(c.campos['data'], '2026-12-08');
    expect(c.campos['hora'], '15:00');
  });

  test('compromisso dia 20 às 14h30', () {
    final c = e('ensaio da banda dia 20 às 14h30');
    expect(c.tipo, Tipo.compromisso);
    expect(c.campos['titulo'], 'Ensaio da banda');
    expect(c.campos['data'], '2026-12-20');
    expect(c.campos['hora'], '14:30');
  });

  test('trabalho completo', () {
    final c = e(
      'Assistente, anote um trabalho de fotografia no Parque Ibirapuera sábado, começa às 9 e termina às 13, vou receber 1500 reais, vou pagar 300 de freelancer, e o trabalho é ensaio de gestante',
    );
    expect(c.tipo, Tipo.trabalho);
    expect(c.campos['local'], 'Parque ibirapuera');
    expect(c.campos['data'], '2026-12-12');
    expect(c.campos['inicio'], '09:00');
    expect(c.campos['fim'], '13:00');
    expect(c.campos['cobrado'], 1500);
    expect(c.campos['freela'], 300);
    expect(c.campos['obs'], 'Ensaio de gestante');
  });

  test('trabalho com mil', () {
    final c = e('trabalho de filmagem de casamento dia 19 das 16 às 23 vou cobrar 4 mil e pagar 800 pro freela');
    expect(c.tipo, Tipo.trabalho);
    expect(c.campos['data'], '2026-12-19');
    expect(c.campos['inicio'], '16:00');
    expect(c.campos['fim'], '23:00');
    expect(c.campos['cobrado'], 4000);
    expect(c.campos['freela'], 800);
  });

  test('tarefa', () {
    final c = e('adicionar tarefa lavar roupa');
    expect(c.tipo, Tipo.tarefa);
    expect(c.campos['titulo'], 'Lavar roupa');
    expect(c.campos['semana'], '2026-12-07');
  });

  test('gasto do trabalho', () {
    final c = e('gastei 80 reais de gasolina');
    expect(c.tipo, Tipo.gastoTrabalho);
    expect(c.campos['valor'], 80);
    expect(c.campos['desc'], 'Gasolina');
  });

  test('gasto pessoal no mercado', () {
    final c = e('gastei 250 no mercado');
    expect(c.tipo, Tipo.gastoPessoal);
    expect(c.campos['valor'], 250);
    expect(c.campos['cat'], 'Mercado');
  });

  test('equipamento vai para gastos pessoais', () {
    final c = e('comprei uma lente por 3.200 reais');
    expect(c.tipo, Tipo.gastoPessoal);
    expect(c.campos['cat'], 'Equipamentos');
    expect(c.campos['valor'], 3200);
  });

  test('recebimento por pix', () {
    final c = e('recebi um pix de 500 reais da Maria');
    expect(c.tipo, Tipo.recebimento);
    expect(c.campos['valor'], 500);
  });

  test('tarefa com prazo continua tarefa', () {
    for (final f in [
      'lavar roupas até às 17',
      'Tarefa: lavar as vasilhas até às 17',
      'lavar as vasilhas até às 5 horas da tarde',
    ]) {
      final c = entender(f, agora: agora);
      expect(c.tipo, Tipo.tarefa, reason: f);
      expect(c.campos['titulo'], endsWith('até 17:00'), reason: f);
    }
  });

  test('na tela de tarefas vira tarefa', () {
    final c = entender('ligar pro cliente amanhã às 10', agora: agora, preferirTarefa: true);
    expect(c.tipo, Tipo.tarefa);
    expect(entender('gastei 20 reais com marmita', agora: agora, preferirTarefa: true).tipo, isNot(Tipo.tarefa));
    expect(entender('cortar o cabelo quarta às 10', agora: agora).tipo, Tipo.compromisso);
  });

  test('trabalho de vários dias', () {
    final c = entender(
      'trabalho de filmagem começa dia 8 às 22h e termina dia 9 às 17h',
      agora: DateTime(2026, 12, 7, 15),
    );
    expect(c.tipo, Tipo.trabalho);
    expect(c.campos['data'], '2026-12-08');
    expect(c.campos['dataFim'], '2026-12-09');
    expect(c.campos['inicio'], '22:00');
    expect(c.campos['fim'], '17:00');
    final u = entender(
      'trabalho no Universo Paralelo dia 26 de dezembro até dia 3 de janeiro',
      agora: DateTime(2026, 12, 7, 15),
    );
    expect(u.campos['data'], '2026-12-26');
    expect(u.campos['dataFim'], '2027-01-03');
  });

  test('comandos: anotar em tarefa / agendar trabalho / frase com ação', () {
    final a = entender('anotar em tarefa, lavar roupa');
    expect(a.tipo, Tipo.tarefa);
    expect(a.campos['titulo'], 'Lavar roupa');
    final b = entender('anotar em tarefa editar vídeo da mistura de corda');
    expect(b.tipo, Tipo.tarefa);
    expect(b.campos['titulo'], 'Editar vídeo da mistura de corda');
    final c = entender('editar vídeo da mistura de corda');
    expect(c.tipo, Tipo.tarefa);
    expect(c.campos['titulo'], 'Editar vídeo da mistura de corda');
    final d = entender('agendar trabalho filmagem casamento dia 20');
    expect(d.tipo, Tipo.trabalho);
    expect(entender('filmagem de casamento dia 20 cobrar 3 mil').tipo, Tipo.trabalho);
  });
}
