import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

// ======================= Endereço → Waze e Google Maps =======================
//
// O campo Endereço aceita: link do Waze, link do Google Maps (curto ou longo)
// ou o endereço/nome escrito. Daqui saem os dois links de rota.

class Destino {
  final double? lat, lng;
  final String? texto; // nome ou endereço, quando não tem coordenada
  final String? waze, maps; // links originais, quando a pessoa colou um
  const Destino({this.lat, this.lng, this.texto, this.waze, this.maps});

  bool get vazio => lat == null && (texto == null || texto!.isEmpty) && waze == null && maps == null;

  String get linkWaze {
    if (lat != null) return 'https://waze.com/ul?ll=$lat,$lng&navigate=yes';
    if (waze != null) return waze!;
    return 'https://waze.com/ul?q=${Uri.encodeComponent(texto ?? '')}&navigate=yes';
  }

  String get linkMaps {
    if (maps != null) return maps!;
    if (lat != null) return 'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng';
    return 'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(texto ?? '')}';
  }
}

bool ehLink(String s) => RegExp(r'^\s*https?://', caseSensitive: false).hasMatch(s);

final _coord = RegExp(r'(-?\d{1,3}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)');

/// Lê o que foi escrito no endereço, sem internet.
Destino lerDestino(String endereco, {String local = ''}) {
  final s = endereco.trim();
  if (s.isEmpty) return Destino(texto: local.trim());
  if (!ehLink(s)) return Destino(texto: s);
  final u = Uri.tryParse(s);
  final host = u?.host.toLowerCase() ?? '';
  if (host.contains('waze.com')) {
    final ll = u!.queryParameters['ll'] ?? u.queryParameters['latlng'];
    final m = ll != null ? _coord.firstMatch(ll) : null;
    if (m != null) return Destino(lat: double.parse(m[1]!), lng: double.parse(m[2]!), waze: s);
    final q = u.queryParameters['q'];
    return Destino(texto: q ?? (local.isEmpty ? null : local), waze: s);
  }
  // Google Maps: procura coordenadas no link (@lat,lng / !3d..!4d.. / q=lat,lng).
  final d3 = RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)').firstMatch(s);
  if (d3 != null) return Destino(lat: double.parse(d3[1]!), lng: double.parse(d3[2]!), maps: s);
  final arroba = RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)').firstMatch(s);
  if (arroba != null) return Destino(lat: double.parse(arroba[1]!), lng: double.parse(arroba[2]!), maps: s);
  for (final k in ['q', 'query', 'destination', 'daddr', 'll']) {
    final v = u?.queryParameters[k];
    if (v == null) continue;
    final m = _coord.firstMatch(v);
    if (m != null) return Destino(lat: double.parse(m[1]!), lng: double.parse(m[2]!), maps: s);
    return Destino(texto: v, maps: s);
  }
  final place = RegExp(r'/place/([^/@?]+)').firstMatch(s);
  if (place != null) return Destino(texto: Uri.decodeComponent(place[1]!.replaceAll('+', ' ')), maps: s);
  return Destino(texto: local.trim(), maps: s);
}

/// Igual a [lerDestino], mas abre link curto (maps.app.goo.gl, goo.gl/maps)
/// pela internet para achar o lugar certo.
Future<Destino> acharDestino(String endereco, {String local = ''}) async {
  final d = lerDestino(endereco, local: local);
  if (d.lat != null || !ehLink(endereco)) return d;
  final u = Uri.tryParse(endereco.trim());
  if (u == null || !(u.host.contains('goo.gl') || u.host.contains('g.co'))) return d;
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    var atual = u;
    for (var i = 0; i < 6; i++) {
      final req = await c.getUrl(atual)
        ..followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 6));
      await res.drain<void>();
      final loc = res.headers.value(HttpHeaders.locationHeader);
      if (loc == null) break;
      atual = atual.resolve(loc);
    }
    c.close(force: true);
    final longo = lerDestino(atual.toString(), local: local);
    return Destino(lat: longo.lat, lng: longo.lng, texto: longo.texto ?? d.texto, maps: endereco.trim());
  } catch (_) {
    return d;
  }
}

/// Abre o Waze já com a rota para o destino.
Future<bool> abrirNoWaze(String endereco, {String local = ''}) async {
  final d = await acharDestino(endereco, local: local);
  if (d.vazio) return false;
  return launchUrl(Uri.parse(d.linkWaze), mode: LaunchMode.externalApplication);
}
