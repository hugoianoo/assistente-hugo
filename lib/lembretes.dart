import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'cartao.dart';
import 'contas.dart';
import 'dados.dart';
import 'tema.dart';

/// Avisos no celular:
/// - tarefas e compromissos com horário: 1 hora, 30 e 15 minutos antes;
/// - trabalhos: às 20h da véspera e ao meio-dia do dia;
/// - contas do mês e fatura do cartão: ao meio-dia da véspera do vencimento.
/// Funciona no celular (Android) e no Mac.
class Lembretes {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _pronto = false;
  static Timer? _espera;
  static String _ultimo = '';
  static const _antes = [60, 30, 15];

  static bool get _suportado =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.macOS);

  static Future<void> iniciar() async {
    if (!_suportado || _pronto) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          macOS: DarwinInitializationSettings(),
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
        alert: true,
        badge: false,
        sound: true,
      );
      _pronto = true;
      Dados.i.addListener(_mudou);
      _mudou();
    } catch (_) {
      // Sem avisos neste aparelho; o resto do app continua funcionando.
    }
  }

  static void _mudou() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 2), _reagendar);
  }

  static Future<void> _reagendar() async {
    final agora = DateTime.now();
    final lista = <(int, String, String, DateTime)>[];
    final itens = [
      ...Dados.i.doTipo(Tipo.tarefa).where((t) => !t.feita),
      ...Dados.i.doTipo(Tipo.compromisso),
      ...Dados.i.doTipo(Tipo.trabalho),
    ];
    for (final t in itens) {
      if (t.data.isEmpty) continue;
      final d = dataDe(t.data);
      final id0 = (t.id.hashCode & 0x0fffffff) * 4;

      if (t.tipo == Tipo.trabalho) {
        // Trabalho: às 20h da véspera e ao meio-dia do dia (se ainda não começou).
        final inicio = t.txt('inicio');
        final local = t.txt('local').isNotEmpty ? ' · ${t.txt('local')}' : '';
        final quando = inicio.isEmpty ? '' : ' às $inicio';
        final avisos = <(DateTime, String)>[
          (DateTime(d.year, d.month, d.day - 1, 20), 'Amanhã$quando$local'),
          if (inicio.isEmpty || inicio.compareTo('12:00') > 0)
            (DateTime(d.year, d.month, d.day, 12), 'Hoje$quando$local'),
        ];
        for (var k = 0; k < avisos.length; k++) {
          final (aviso, texto) = avisos[k];
          if (aviso.isAfter(agora)) lista.add((id0 + k, 'Trabalho: ${t.titulo}', texto, aviso));
        }
        continue;
      }

      // Tarefa e compromisso com horário: 1 hora, 30 e 15 minutos antes.
      final hora = t.hora;
      if (hora.isEmpty) continue;
      final p = hora.split(':');
      final quando = DateTime(
        d.year,
        d.month,
        d.day,
        int.tryParse(p[0]) ?? 0,
        p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0,
      );
      for (var k = 0; k < _antes.length; k++) {
        final m = _antes[k];
        final aviso = quando.subtract(Duration(minutes: m));
        if (aviso.isBefore(agora)) continue;
        lista.add((id0 + k, t.titulo, '${m == 60 ? 'Daqui a 1 hora' : 'Daqui a $m minutos'} ($hora)', aviso));
      }
    }
    // Contas do mês: ao meio-dia da véspera do vencimento (se ainda não pagou).
    for (final c in Dados.i.doTipo(Tipo.conta)) {
      final id0 = (c.id.hashCode & 0x0fffffff) * 4;
      for (var k = 0; k < 2; k++) {
        final m = DateTime(agora.year, agora.month + k);
        final mes = mesDe(m);
        final venc = vencimentoNoMes(c, mes);
        final aviso = DateTime(venc.year, venc.month, venc.day - 1, 12);
        if (!aviso.isAfter(agora) || pagamentoNoMes(c, mes) != null) continue;
        lista.add((id0 + k, 'Vence amanhã: ${c.titulo}', 'Valor médio ${reais(c.valor('valor'))}', aviso));
      }
    }
    // Fatura do cartão: ao meio-dia da véspera do vencimento (se ainda não pagou).
    for (final c in Dados.i.doTipo(Tipo.cartao)) {
      final id0 = (c.id.hashCode & 0x0fffffff) * 4 + 2;
      for (var k = 0; k < 2; k++) {
        final mes = mesDe(DateTime(agora.year, agora.month + k));
        final venc = vencimentoFatura(c, mes);
        final aviso = DateTime(venc.year, venc.month, venc.day - 1, 12);
        final total = totalFatura(c, mes);
        if (!aviso.isAfter(agora) || total <= 0 || pagamentoFatura(c, mes) != null) continue;
        lista.add((id0 + k * 0x10000000, 'Fatura ${c.titulo} vence amanhã', 'Total ${reais(total)}', aviso));
      }
    }
    final chave = lista.map((e) => '${e.$1}|${e.$2}|${e.$4}').join(';');
    if (chave == _ultimo) return;
    _ultimo = chave;
    await _plugin.cancelAll();
    const detalhes = NotificationDetails(
      android: AndroidNotificationDetails(
        'tarefas',
        'Avisos',
        channelDescription: 'Avisos de tarefas, compromissos e trabalhos',
        importance: Importance.max,
        priority: Priority.high,
      ),
      macOS: DarwinNotificationDetails(presentSound: true),
    );
    for (final (id, titulo, texto, aviso) in lista) {
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: titulo,
          body: texto,
          scheduledDate: tz.TZDateTime.from(aviso, tz.UTC),
          notificationDetails: detalhes,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (_) {
        await _plugin.zonedSchedule(
          id: id,
          title: titulo,
          body: texto,
          scheduledDate: tz.TZDateTime.from(aviso, tz.UTC),
          notificationDetails: detalhes,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }
}
