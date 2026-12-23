import 'dart:async';

/// Uma conversa com o microfone. O reconhecedor do aparelho para sozinho numa
/// pausa curta; aqui a frase continua: ele é ligado de novo e os pedaços são
/// emendados, até a pessoa tocar em parar ou ficar [silencio] sem falar.
class Escuta {
  /// Liga e desliga o reconhecedor do aparelho.
  final Future<void> Function() ligar, desligar;

  /// Texto até agora, a cada palavra.
  final void Function(String texto) aoMudar;

  /// Acabou: o texto inteiro (pode ser vazio) e o erro, se foi por erro.
  final void Function(String texto, String? erro) aoTerminar;
  final Duration silencio, esperaInicial;

  Escuta({
    required this.ligar,
    required this.desligar,
    required this.aoMudar,
    required this.aoTerminar,
    this.silencio = const Duration(seconds: 5),
    this.esperaInicial = const Duration(seconds: 9),
  });

  String _pronto = '', _parcial = '';
  bool _ativa = false, _encerrando = false;
  Timer? _tSilencio, _tReligar;
  String? _tropeco;

  bool get ativa => _ativa;
  String get texto => [_pronto, _parcial].where((e) => e.isNotEmpty).join(' ');

  Future<void> comecar() async {
    _ativa = true;
    _contarSilencio(esperaInicial);
    await _ligar();
  }

  void _contarSilencio(Duration d) {
    _tSilencio?.cancel();
    _tSilencio = Timer(d, parar);
  }

  Future<void> _ligar() async {
    try {
      await ligar();
    } catch (e) {
      _acabar('$e');
    }
  }

  void _guardarParcial() {
    _pronto = texto;
    _parcial = '';
  }

  void _religar(Duration depois) {
    if (!_ativa || _encerrando) return;
    _tReligar?.cancel();
    _tReligar = Timer(depois, () {
      if (!_ativa || _encerrando) return;
      _guardarParcial();
      _ligar();
    });
  }

  /// Chegou texto do reconhecedor.
  void resultado(String t, {required bool fim}) {
    if (!_ativa) return;
    t = t.trim();
    if (t.isNotEmpty && t != _parcial) {
      _parcial = t;
      if (!_encerrando) _contarSilencio(silencio);
      aoMudar(texto);
    }
    if (!fim) return;
    _guardarParcial();
    _religar(const Duration(milliseconds: 250));
  }

  /// O reconhecedor parou sozinho. O texto final ainda pode chegar logo depois.
  void parou() => _religar(const Duration(milliseconds: 1200));

  void erro(String codigo) {
    if (!_ativa || _encerrando) return;
    // "Não entendi" e "ninguém falou" são só pausas: continua ouvindo.
    const pausas = {'error_no_match', 'error_speech_timeout', 'error_busy', 'error_client', 'error_retry'};
    // Tropeços ao desligar e ligar de novo: tenta outra vez, mas se nada for
    // ouvido até o fim, conta qual foi.
    const tropecos = {
      'error_request_cancelled',
      'error_speech_recognizer_already_active',
      'error_speech_recognizer_connection_interrupted',
      'error_unknown',
    };
    if (tropecos.contains(codigo)) _tropeco = codigo;
    if (pausas.contains(codigo) || tropecos.contains(codigo)) {
      _religar(const Duration(milliseconds: 500));
    } else {
      _tSilencio?.cancel();
      _tReligar?.cancel();
      desligar();
      _acabar(codigo);
    }
  }

  /// A pessoa tocou em parar, ou ficou em silêncio.
  Future<void> parar() async {
    if (!_ativa || _encerrando) return;
    _encerrando = true;
    _tSilencio?.cancel();
    _tReligar?.cancel();
    try {
      await desligar();
    } catch (_) {}
    // A última palavra às vezes chega um instante depois de desligar.
    _tReligar = Timer(const Duration(milliseconds: 500), () => _acabar(null));
  }

  void _acabar(String? erro) {
    if (!_ativa) return;
    final t = texto;
    cancelar();
    aoTerminar(t, erro ?? (t.isEmpty ? _tropeco : null));
  }

  void cancelar() {
    _ativa = false;
    _tSilencio?.cancel();
    _tReligar?.cancel();
  }
}
