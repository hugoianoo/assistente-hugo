import 'package:assistente_hugo/freelancers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('telefone vira número do WhatsApp com 55', () {
    expect(foneWhats('(31) 99999-8888'), '5531999998888');
    expect(foneWhats('031 99999-8888'), '5531999998888');
    expect(foneWhats('+55 31 99999-8888'), '5531999998888');
  });

  test('resumo para o freelancer', () {
    final r = resumoParaFreela({
      'titulo': 'Casamento Ana e João',
      'local': 'Espaço Verde',
      'endereco': 'Rua A, 10',
      'data': '2026-12-20',
      'dataFim': '2026-12-20',
      'inicio': '16:00',
      'fim': '23:00',
      'obs': 'Evento ao ar livre, levar roupa social.',
    }, 300);
    expect(r, contains('*Casamento Ana e João*'));
    expect(r, contains('Espaço Verde — Rua A, 10'));
    expect(r, contains('Domingo, 20/12/2026'));
    expect(r, contains('Começa: 16:00'));
    expect(r, contains('Termina: 23:00'));
    expect(r, contains('R\$'));
    expect(r, contains('300,00'));
    expect(r, contains('levar roupa social'));
  });
}
