import 'dados.dart';
import 'tema.dart';
import 'voz.dart';

// ======================= Comandos fixos =======================
//
// "Adicionar" + nome da aba + nome do que é + cada campo pelo nome dele:
//   "adicionar trabalho aniversário da Júlia, local Âmbar, data 25 de dezembro,
//    horário de início 19 horas, horário de término 23 horas, quanto cobrei 800"
// O comando decide a aba. Os campos vêm em qualquer ordem e cada um vai até o
// nome do próximo. O que não foi falado fica vazio, para completar na tela.

const _verbo =
    r'(?:adicionar|adiciona|adicione|colocar|coloca|coloque|anotar|anota|anote|botar|bota|bote|criar|cria|crie|lançar|lança|lance|incluir|inclui|inclua|agendar|agenda|agende|marcar|marca|marque|cadastrar|cadastra|cadastre)';
const _ligacao = r'(?:(?:em|na|no|nas|nos|ao|aos|à|às|a|o|um|uma|novo|nova|minha|minhas|meu)\s+)*';

/// Nome da aba → tipo. A ordem importa: os mais específicos primeiro.
const _abas = [
  (r'(?:agenda\s+de\s+)?(?:trabalhos?|jobs?)', Tipo.trabalho),
  (r'financeiro(?:\s+d[eo]\s+trabalho)?|gastos?\s+d[eo]\s+trabalho', Tipo.gastoTrabalho),
  (r'assinaturas?', Tipo.assinatura),
  (r'(?:compras?\s+(?:no|do|de)\s+)?cart(?:ão|ao|ões)(?:\s+de\s+cr[ée]dito)?', Tipo.compraCartao),
  (r'(?:lista\s+d[eo]\s+)?(?:super)?mercado', Tipo.mercado),
  (r'(?:lista\s+de\s+)?desejos?', Tipo.desejo),
  (r'(?:lista\s+de\s+)?tarefas?(?:\s+da\s+semana)?', Tipo.tarefa),
  (r'(?:gastos?\s+)?recorrentes?|contas?\s+d[eo]\s+m[êe]s', Tipo.conta),
  (r'(?:meus\s+)?gastos?(?:\s+pessoa(?:l|is))?', Tipo.gastoPessoal),
  (r'(?:outros\s+)?recebimentos?', Tipo.recebimento),
  (r'agenda(?:\s+d[eo]\s+m[êe]s)?|compromissos?', Tipo.compromisso),
];

const _hora = r'(?:hor[áa]rio|hora)\s+(?:(?:de|do|da|para|pra)\s+)?';
const _camposDeHora = [
  ('fim', '$_hora(?:t[ée]rmino|terminar|fim|final|acabar|sa[íi]da)'),
  ('inicio', '$_hora(?:in[íi]cio|iniciar|começar|começo|entrada)'),
];
const _camposDeData = [
  ('dataFim', r'data\s+(?:de\s+|do\s+|da\s+)?(?:t[ée]rmino|fim|final)'),
  ('data', r'data(?:\s+(?:de\s+|do\s+|da\s+)?(?:in[íi]cio|trabalho|compra|evento))?'),
];
const _valor = ('valor', r'valor(?:\s+(?:total|m[ée]dio|aproximado))?|preço|quanto\s+(?:custou|custa|paguei|gastei)');

/// Nome falado de cada campo, por tipo (os mais específicos primeiro).
const _campos = <String, List<(String, String)>>{
  Tipo.trabalho: [
    ('entrega', r'(?:data|dia)\s+(?:de|da|para)\s+entrega'),
    (
      'entregaHora',
      '$_hora'
          r'entrega',
    ),
    ..._camposDeHora,
    ..._camposDeData,
    ('inicio', r'hor[áa]rio'),
    ('endereco', r'endereço'),
    ('local', r'local'),
    (
      'freela',
      r'quanto\s+(?:eu\s+)?(?:pago|paguei|vou\s+pagar)(?:\s+(?:de|pro|para\s+o|ao)\s+(?:freelancer|freela))?|(?:valor\s+do\s+)?(?:freelancer|freela)',
    ),
    ('cobrado', r'quanto\s+(?:eu\s+)?(?:cobrei|cobro|vou\s+cobrar|vou\s+receber)|valor(?:\s+cobrado)?|cobrei'),
    ('obs', r'observaç(?:ão|ões)|obs'),
  ],
  Tipo.compromisso: [..._camposDeHora, ..._camposDeData, ('inicio', r'hor[áa]rio')],
  Tipo.tarefa: [
    ('data', r'data(?:\s+(?:de|da|para)\s+entrega)?|dia\s+(?:de|da)\s+entrega'),
    ('inicio', r'hor[áa]rio(?:\s+(?:de|da)\s+entrega)?'),
  ],
  Tipo.gastoTrabalho: [_valor, ('data', r'data')],
  Tipo.gastoPessoal: [_valor, ('data', r'data'), ('cat', r'categoria')],
  Tipo.recebimento: [_valor, ('data', r'data')],
  Tipo.assinatura: [
    _valor,
    ('dia', r'(?:dia|data)\s+(?:da|de|do)\s+(?:cobrança|vencimento|pagamento)|vencimento|cobrança|data|dia'),
    ('cat', r'tipo|categoria'),
  ],
  Tipo.conta: [_valor, ('dia', r'(?:dia|data)\s+(?:da|de|do)\s+(?:cobrança|vencimento|pagamento)|vencimento|data|dia')],
  Tipo.compraCartao: [_valor, ('data', r'data(?:\s+da\s+compra)?'), ('parcelas', r'parcelas|parcelad[oa]\s+em')],
  Tipo.desejo: [_valor, ('cat', r'categoria')],
};

// ---------- pedaços da frase ----------

const _mesesRe = r'(?:janeiro|fevereiro|março|abril|maio|junho|julho|agosto|setembro|outubro|novembro|dezembro)';
const _dataRe =
    r'(?:\b(?:depois\s+de\s+)?amanhã\b|\bhoje\b|\bontem\b|'
    r'\b(?:(?:na|no|nesta|nessa|neste|nesse)\s+)?(?:(?:próxim[ao]|proxim[ao])\s+)?(?:segunda(?!\s+via)|terça|quarta|quinta|sexta|sábado|sabado|domingo)(?:-feira|\s+feira)?(?:\s+que\s+vem)?\b|'
    r'\b(?:no\s+)?dia\s+\d{1,2}(?:\s+de\s+'
    '$_mesesRe'
    r')?(?:\s+de\s+\d{4})?\b|\b\d{1,2}\s+de\s+'
    '$_mesesRe'
    r'(?:\s+de\s+\d{4})?\b|\b\d{1,2}/\d{1,2}(?:/\d{2,4})?\b)';
const _horaRe =
    r'(?:\b(?:até\s+)?(?:às|as|das|pelas)\s+\d{1,2}(?::\d{2}|h\d{2}|\s*h(?:oras?)?\b|\s+e\s+meia\b)?(?:\s+da\s+(?:manhã|tarde|noite))?\b|'
    r'\b\d{1,2}(?::\d{2}|h\d{2}|\s*h(?:oras?)?\b|\s+e\s+meia\b)(?:\s+da\s+(?:manhã|tarde|noite))?|'
    r'\b\d{1,2}\s+da\s+(?:manhã|tarde|noite)\b|\b(?:ao\s+)?meio[- ]dia\b)';
const _numRe = r'(?:\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)';
const _precoCerto =
    r'(?:\b(?:por|de|a)\s+)?(?:r\$\s*'
    '$_numRe'
    r'(?:\s*mil\b(?:\s+e\s+\d{1,3})?)?|'
    '\\b$_numRe'
    r'\s*mil\b(?:\s+e\s+\d{1,3}\b)?(?:\s+reais)?|'
    '\\b$_numRe'
    r'\s*(?:reais|real|contos?)\b(?:\s+e\s+\d{1,2}\b(?:\s+centavos)?)?|\bmil\s+(?:e\s+\d{1,3}\s+)?reais\b|\b\d+,\d{2}\b)';

String _limpo(String s) {
  var t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  t = t.replaceAll(RegExp(r'^[\s,.:;-]+|[\s,.:;-]+$'), '');
  t = t.replaceAll(rx(r'^(?:de|do|da|que|é)\s+'), '');
  t = t.replaceAll(rx(r'\s+(?:às|as|de|do|da|no|na|em|e|por|até|para|pra)$'), '');
  t = t.replaceAll(RegExp(r'^[\s,.:;-]+|[\s,.:;-]+$'), '');
  return t.isEmpty ? '' : maiuscula(t);
}

String _semDatas(String s) => s.replaceAll(rx(_dataRe), ' ').replaceAll(rx(_horaRe), ' ');

const _numeros = {
  'primeiro': '1', 'uma': '1', 'um': '1', 'duas': '2', 'dois': '2', 'três': '3', 'quatro': '4', 'cinco': '5', //
  'seis': '6', 'sete': '7', 'oito': '8', 'nove': '9', 'dez': '10', 'onze': '11', 'doze': '12',
};

/// Troca o número por extenso do começo: "oito da noite" → "8 da noite".
String _emNumero(String s) {
  var t = s.trim().toLowerCase();
  _numeros.forEach((k, v) => t = t.replaceFirst(rx('^((?:dia|às|as)\\s+)?$k\\b'), v));
  return t;
}

/// Dia falado num campo de data: "25 de dezembro", "dia 25", "25/12", "sábado".
String? _dia(String s, DateTime agora) {
  final t = _emNumero(s);
  return lerData(t, agora) ?? (RegExp(r'^\d{1,2}(?!\d|[:/h])').hasMatch(t) ? lerData('dia $t', agora) : null);
}

/// Horas faladas num campo: "19", "19 horas", "7 da noite", "das 19 às 23".
List<String> _horasDe(String s) {
  // "de 7 às 19", "das 7 às 19", "entre 7 e 19", "7 a 19", "7 até as 19".
  final entre = rx(r'^\s*entre\b').hasMatch(s);
  var t = _emNumero(s.replaceFirst(rx(r'^\s*(?:de|das|da|do|entre|a partir das?)\s+(?:as\s+)?'), ''));
  t = t.replaceFirstMapped(
    rx('^(\\d{1,2}(?::\\d{2}|h\\d{2}|\\s*h(?:oras?)?)?)\\s+(?:${entre ? 'e|' : ''}a|até)\\s+(?:as\\s+|às\\s+)?(?=\\d)'),
    (m) => '${m[1]} às ',
  );
  if (rx(r'^(?:à\s+)?meia[- ]noite').hasMatch(t)) return ['00:00'];
  t = t.replaceFirstMapped(RegExp(r'^((?:às|as)\s+)?(\d{1,2})\s+e\s+(\d{2})\b'), (m) => '${m[2]}:${m[3]}');
  if (RegExp(r'^\d').hasMatch(t)) t = 'às $t';
  return lerHoras(' $t ');
}

/// "800", "1.500", "2 mil e 500", "20 reais e 90", "R$ 20,90".
double dinheiroFalado(String s) {
  final t = s.toLowerCase();
  final mil = RegExp('($_numRe)?\\s*\\bmil\\b(?:\\s+e\\s+(\\d{1,3}))?').firstMatch(t);
  if (mil != null) return (mil[1] == null ? 1 : numero(mil[1])) * 1000 + numero(mil[2]);
  final cent = RegExp(r'(\d+)\s*(?:reais|real)?\s+e\s+(\d{1,2})\b').firstMatch(t);
  if (cent != null) return numero(cent[1]) + numero(cent[2]) / 100;
  return numero(RegExp(_numRe).firstMatch(t)?[0]);
}

/// Tira o preço solto da frase: ("gasolina 80 reais") → (80, "gasolina ").
(double, String) _tirarPreco(String s) {
  final m = rx(_precoCerto).firstMatch(s) ?? rx('(?:\\b(?:por|de)\\s+)?\\b$_numRe\\b').allMatches(s).lastOrNull;
  if (m == null) return (0, s);
  return (dinheiroFalado(m[0]!), '${s.substring(0, m.start)} ${s.substring(m.end)}');
}

/// Onde acaba o nome do trabalho (ou do local) numa frase corrida.
int _fimDoNome(String s) =>
    rx(
      '[,.;]|$_dataRe|$_horaRe|$_precoCerto|\\b(?:começa|começando|termina|até|vou|cobrar|cobrei|cobrando|receber|pagar|valor)\\b',
    ).firstMatch(s)?.start ??
    s.length;

/// Entende os comandos fixos. Devolve null se a frase não começa com um deles
/// (aí vale o entendimento livre, de [entender]). [cartoes]: id → nome.
Comando? entenderComando(String frase, {DateTime? agora, Map<String, String> cartoes = const {}}) {
  final now = agora ?? DateTime.now();
  final s = frase.replaceAll(RegExp(r'\s+'), ' ').trim().replaceFirst(rx(r'^(?:ok\s+)?assistente[,!.]?\s*'), '');

  String? tipo;
  var resto = '';
  for (final (nome, t) in _abas) {
    // "trabalho ..." vale mesmo sem o "adicionar" na frente.
    final verbo = t == Tipo.trabalho ? '(?:$_verbo\\s+)?' : '$_verbo\\s+';
    final m = rx('^$verbo$_ligacao(?:$nome)\\b[\\s,:.;-]*').firstMatch(s);
    if (m == null) continue;
    tipo = t;
    resto = s.substring(m.end);
    break;
  }
  if (tipo == null) return null;
  if (tipo == Tipo.mercado) return Comando(tipo, {'texto': resto.trim()});

  // Separa a frase nos nomes dos campos.
  final defs = _campos[tipo]!;
  final marcas = rx('\\b(?:${defs.map((d) => '(${d.$2})').join('|')})\\b').allMatches(resto).toList();
  var livre = marcas.isEmpty ? resto : resto.substring(0, marcas.first.start);
  final falado = <String, String>{};
  for (var i = 0; i < marcas.length; i++) {
    final m = marcas[i];
    final chave = defs[[for (var g = 1; g <= defs.length; g++) m.group(g)].indexWhere((x) => x != null)].$1;
    final v = resto
        .substring(m.end, i + 1 < marcas.length ? marcas[i + 1].start : resto.length)
        .replaceFirst(rx(r'^(?:\s*(?::|,|é\b|foi\b|vai ser\b|será\b))+'), '')
        .replaceAll(RegExp(r'^[\s,.:;-]+|[\s,.;:-]+$'), '')
        .replaceFirst(rx(r'\s+e$'), '');
    if (v.isNotEmpty) falado[chave] = v;
  }

  // "local Âmbar sábado às 15": o que vem depois do nome volta para a frase livre.
  final local = falado['local'];
  if (local != null) {
    final fim = _fimDoNome(local);
    if (fim > 0) {
      falado['local'] = local.substring(0, fim);
      livre = '$livre, ${local.substring(fim)}';
    }
  }

  switch (tipo) {
    case Tipo.trabalho:
      return Comando(tipo, _trabalho(livre, falado, now));
    case Tipo.compromisso || Tipo.tarefa:
      final c = <String, dynamic>{'titulo': _limpo(_semDatas(livre))};
      final horas = [
        ...lerHoras(' $livre '),
        if (falado['data'] != null) ...lerHoras(' ${falado['data']} '),
        if (falado['inicio'] != null) ..._horasDe(falado['inicio']!),
      ];
      c['data'] = _dia(falado['data'] ?? '', now) ?? lerData(' $livre ', now) ?? iso(now);
      c['hora'] = horas.firstOrNull ?? '';
      if (tipo == Tipo.tarefa) {
        c['feita'] = false;
        c['semana'] = iso(segunda(dataDe(c['data'])));
      } else {
        c['fim'] = _horasDe(falado['fim'] ?? '').firstOrNull ?? (horas.length > 1 ? horas[1] : '');
        final df = falado['dataFim'] != null ? _dia(falado['dataFim']!, now) : null;
        c['dataFim'] = _depoisDe(df, c['data'], falado['dataFim']);
      }
      return Comando(tipo, c);
    default:
      return Comando(tipo, _comValor(tipo, livre, falado, now, cartoes));
  }
}

/// O dia foi falado? (A data de entrega não conta.)
bool falouDia(String frase) {
  final s = frase.replaceAll(rx('(?:data|dia)\\s+(?:de|da|para)\\s+entrega\\s+(?:$_dataRe|\\d{1,2})'), ' ');
  return rx(_dataRe).hasMatch(s) || rx(r'\bdata\s+(?:de\s+in[íi]cio\s+)?\d').hasMatch(s);
}

/// "Entrega dia 5" de um trabalho do dia 25 é no mês seguinte.
String _depoisDe(String? dia, String inicio, String? falado) {
  if (dia == null) return '';
  if (rx(_mesesRe).hasMatch(falado ?? '') || (falado ?? '').contains('/')) return dia;
  var d = dataDe(dia);
  for (var k = 0; k < 24 && iso(d).compareTo(inicio) < 0; k++) {
    d = DateTime(d.year, d.month + 1, d.day);
  }
  return iso(d);
}

Map<String, dynamic> _trabalho(String livre, Map<String, String> falado, DateTime now) {
  // A frase corrida ("sábado às 15, no Lago Sul, cobrar 800") continua valendo.
  final c = entender('trabalho $livre', agora: now).campos;
  String original(String v) {
    final i = livre.toLowerCase().indexOf(v.toLowerCase());
    return v.isEmpty || i < 0 ? v : maiuscula(livre.substring(i, i + v.length));
  }

  var nome = _limpo(livre.substring(0, _fimDoNome(livre)));
  if (nome.isEmpty) {
    final t = _semDatas(livre).replaceFirst(RegExp(r'^[\s,.:;-]+'), '');
    nome = _limpo(t.substring(0, _fimDoNome(t)));
  }
  nome = _limpo(nome.replaceFirst(rx(r'^(?:no|na|em)\s+'), ''));
  c['titulo'] = nome;
  c['local'] = falado['local'] != null ? _limpo(falado['local']!) : original(c['local']);
  c['obs'] = falado['obs'] != null ? maiuscula(falado['obs']!) : original(c['obs']);
  if (falado['endereco'] != null) c['endereco'] = maiuscula(falado['endereco']!);

  final data = falado['data'];
  if (data != null) {
    c['data'] = _dia(data, now) ?? c['data'];
    final h = lerHoras(' ${data.toLowerCase()} ');
    if (h.isNotEmpty) c['inicio'] = h[0];
    if (h.length > 1) c['fim'] = h[1];
  }
  final ini = _horasDe(falado['inicio'] ?? '');
  if (ini.isNotEmpty) c['inicio'] = ini[0];
  if (ini.length > 1) c['fim'] = ini[1];
  final fim = _horasDe(falado['fim'] ?? '');
  if (fim.isNotEmpty) c['fim'] = fim[0];
  if (falado['dataFim'] != null) {
    c['dataFim'] = _depoisDe(_dia(falado['dataFim']!, now), c['data'], falado['dataFim']);
  }
  final entrega = falado['entrega'];
  if (entrega != null) {
    c['entrega'] = _depoisDe(_dia(entrega, now), c['data'], entrega);
    c['entregaHora'] = lerHoras(' ${entrega.toLowerCase()} ').firstOrNull ?? '';
  }
  final he = _horasDe(falado['entregaHora'] ?? '');
  if (he.isNotEmpty) c['entregaHora'] = he[0];
  if (falado['cobrado'] != null) c['cobrado'] = dinheiroFalado(falado['cobrado']!);
  if (falado['freela'] != null) c['freela'] = dinheiroFalado(falado['freela']!);
  return c;
}

/// Gastos, recebimento, assinatura, gasto recorrente, compra no cartão e desejo.
Map<String, dynamic> _comValor(
  String tipo,
  String livre,
  Map<String, String> falado,
  DateTime now,
  Map<String, String> cartoes,
) {
  final c = <String, dynamic>{};
  final tudo = '$livre ${falado.values.join(' ')}';
  var t = livre;
  var valor = 0.0;

  if (tipo == Tipo.compraCartao) {
    for (final e in cartoes.entries) {
      final r = rx('(?:\\b(?:no|do|cartão)\\s+)*\\b${RegExp.escape(e.value)}\\b');
      if (!r.hasMatch(tudo)) continue;
      c['cartao'] = e.key;
      t = t.replaceFirst(r, ' ');
      break;
    }
    final porParcela = rx(
      '(?:\\bem\\s+)?\\b(\\d{1,2})\\s*(?:x|vezes|parcelas)\\s+de\\s+(?:r\\\$\\s*)?($_numRe)(?:\\s*reais)?',
    ).firstMatch(t);
    final vezes = rx(r'(?:\b(?:parcelad[oa]\s+)?em\s+)?\b(\d{1,2})\s*(?:x|vezes|parcelas)(?![\p{L}\d])');
    if (porParcela != null) {
      c['parcelas'] = int.parse(porParcela[1]!);
      valor = numero(porParcela[2]) * int.parse(porParcela[1]!);
      t = t.replaceRange(porParcela.start, porParcela.end, ' ');
    } else {
      final v = vezes.firstMatch(tudo);
      if (v != null) c['parcelas'] = int.parse(v[1]!);
      t = t.replaceFirst(vezes, ' ');
    }
    if (falado['parcelas'] != null) c['parcelas'] = numero(_emNumero(falado['parcelas']!)).toInt();
    c['parcelas'] = ((c['parcelas'] as int?) ?? 1).clamp(1, 24);
    t = t.replaceAll(rx(r'\bà\s+vista\b'), ' ');
  }
  if (tipo == Tipo.assinatura) {
    c['periodo'] = rx(r'\b(?:anual|por ano|todo ano)\b').hasMatch(tudo) ? 'anual' : 'mensal';
    t = t.replaceAll(rx(r'\b(?:anual|mensal|por ano|por mês|todo ano|todo mês)\b'), ' ');
  }

  if (tipo == Tipo.assinatura || tipo == Tipo.conta) {
    final dia = falado['dia'];
    final d = dia != null ? _dia(dia, now) : null;
    if (d != null) {
      // "dia 31" num mês curto não pode virar dia 1.
      final n = numero(RegExp(r'\d{1,2}').firstMatch(_emNumero(dia!))?[0]).toInt();
      c['dia'] = n >= 1 && n <= 31 ? n : dataDe(d).day;
      if (rx('$_mesesRe|/').hasMatch(dia)) c['mes'] = dataDe(d).month;
    }
    // "dia 6 20,90": o preço veio junto, depois do dia.
    if (dia != null && falado['valor'] == null) {
      final m = rx(_precoCerto).firstMatch(dia);
      if (m != null) valor = dinheiroFalado(m[0]!);
    }
  } else if (tipo != Tipo.desejo) {
    c['data'] = _dia(falado['data'] ?? '', now) ?? lerData(' $livre ', now) ?? iso(now);
  }

  if (tipo != Tipo.desejo) t = _semDatas(t);
  if (falado['valor'] != null) {
    valor = dinheiroFalado(falado['valor']!);
  } else if (valor == 0) {
    (valor, t) = _tirarPreco(t);
  }
  final nome = _limpo(t);
  c['valor'] = valor;
  c[tipo == Tipo.gastoTrabalho || tipo == Tipo.gastoPessoal || tipo == Tipo.recebimento ? 'desc' : 'titulo'] = nome;

  if (tipo == Tipo.gastoPessoal) c['cat'] = _daLista(categorias, falado['cat']) ?? categoriaDoGasto(nome);
  if (tipo == Tipo.assinatura || tipo == Tipo.desejo) c['cat'] = falado['cat'] ?? '';
  return c;
}

/// Acha na lista o nome mais parecido com o que foi falado ("roupas" → "Roupa").
String? daLista(List<String> lista, String? falado) => _daLista(lista, falado);
String? _daLista(List<String> lista, String? falado) {
  final f = (falado ?? '').toLowerCase().trim();
  if (f.length < 3) return null;
  for (final x in lista) {
    final l = x.toLowerCase();
    if (l == f || l.startsWith(f) || f.startsWith(l)) return x;
  }
  final p = f.split(' ').first;
  return p.length < 4 ? null : lista.where((x) => x.toLowerCase().contains(p)).firstOrNull;
}
