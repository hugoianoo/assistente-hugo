import 'package:assistente_hugo/freelancers.dart';
import 'package:assistente_hugo/mapas.dart';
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

  test('endereço vira link do Waze e do Google Maps', () {
    final a = lerDestino('Rua das Flores, 100, Belo Horizonte');
    expect(a.linkWaze, startsWith('https://waze.com/ul?q=Rua%20das%20Flores'));
    expect(a.linkMaps, contains('destination=Rua%20das%20Flores'));
    final b = lerDestino('https://www.google.com/maps/place/Mineir%C3%A3o/@-19.8658,-43.9711,17z/data=!3m1');
    expect(b.lat, closeTo(-19.8658, 0.0001));
    expect(b.linkWaze, 'https://waze.com/ul?ll=-19.8658,-43.9711&navigate=yes');
    final c = lerDestino('https://waze.com/ul?ll=-19.9,-43.9&navigate=yes');
    expect(c.lat, -19.9);
    expect(c.linkMaps, contains('destination=-19.9,-43.9'));
    final r = resumoParaFreela({'titulo': 'Show', 'endereco': 'https://waze.com/ul?ll=-19.9,-43.9'}, 0);
    expect(r, contains('• Waze: https://waze.com/ul?ll=-19.9,-43.9'));
    expect(r, isNot(contains('• Local: https')));
  });
}
