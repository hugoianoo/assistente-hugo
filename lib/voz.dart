import 'dados.dart';
import 'tema.dart';

/// Entende frases faladas ou escritas em português e devolve o tipo de
/// registro com os campos preenchidos. O app mostra o formulário já
/// preenchido para a pessoa conferir antes de salvar.
class Comando {
  final String tipo;
  final Map<String, dynamic> campos;
  Comando(this.tipo, this.campos);
}

const _semana = {
  'segunda': 1, 'terça': 2, 'terca': 2, 'quarta': 3, 'quinta': 4,
  'sexta': 5, 'sábado': 6, 'sabado': 6, 'domingo': 7,
};

const _numeros = {
  'uma': 1, 'um': 1, 'duas': 2, 'dois': 2, 'três': 3, 'tres': 3, 'quatro': 4,
  'cinco': 5, 'seis': 6, 'sete': 7, 'oito': 8, 'nove': 9, 'dez': 10,
  'onze': 11, 'doze': 12,
};

Comando entender(String frase, {DateTime? agora, bool preferirTarefa = false}) {
  final now = agora ?? DateTime.now();
  var s = ' ${frase.toLowerCase().trim()} ';
  s = s.replaceAll(_r(r'^\s*(ok\s+)?assistente[,!.]?\s*'), ' ');
  s = s.replaceAll(_r(r'\s+'), ' ');
  // Comandos fixos no começo da frase:
  //   "anotar em tarefa, lavar roupa" → tarefa "Lavar roupa"
  //   "agendar trabalho, ..."         → Agenda de trabalho
  final cmdTarefa = _r(
    r'^\s*(?:anotar|anota|anote|adicionar|adiciona|adicione|colocar|coloca|coloque|bota|bote|criar|cria|crie)?\s*(?:uma\s+)?(?:em|na|nas|no|nos|como)?\s*(?:minhas\s+)?tarefas?\b[\s,:.;-]*',
  ).firstMatch(s);
  final forcarTarefa = cmdTarefa != null && cmdTarefa.end < s.length;
  if (forcarTarefa) s = ' ${s.substring(cmdTarefa.end)}';
  final forcarTrabalho = !forcarTarefa && _r(r'^\s*(?:agendar|agenda|agende|marcar|marca|marque)\s+(?:um\s+)?(?:trabalho|job)\b').hasMatch(s);
  // números por extenso simples antes de "horas"/"da manhã"
  _numeros.forEach((k, v) {
    s = s.replaceAll(_r('(?<=\\s)$k(?=\\s+(hora|horas|h\\b|da manhã|da tarde|da noite|e meia))'), '$v');
  });
  s = s.replaceAllMapped(_r(r'(\d+(?:[.,]\d+)?)\s*mil\b'),
      (m) => (numero(m[1]) * 1000).toStringAsFixed(0));

  final data = _data(s, now);
  final horas = _horas(s);

  // Frase que começa com uma ação ("editar vídeo...") é tarefa, não trabalho novo.
  final comecaComAcao = _r(
    r'^\s*(?:(?:eu\s+)?(?:preciso|tenho que|tenho de|vou)\s+)?(?:editar|edita|entregar|entrega|revisar|revisa|mandar|manda|enviar|envia|exportar|exporta|terminar|termina|finalizar|finaliza|fazer|faz|tratar|trata|renderizar|subir|postar|posta|organizar|organiza|baixar|baixa|separar|separa|selecionar|seleciona|cortar|corta|montar|monta|ligar|liga|responder|responde|cobrar|cobra|levar|leva|buscar|busca|lavar|lava|limpar|limpa)\b',
  ).hasMatch(s);
  final ehTrabalho = forcarTrabalho ||
      (!forcarTarefa &&
          !comecaComAcao &&
          _r(r'\b(trabalho|job|freela|fotografia|filmagem|vídeo|video|casamento|ensaio fotográfico)\b').hasMatch(s) &&
          !_r(r'\b(gastei|gasto|paguei)\b').hasMatch(s));
  final ehGasto = !forcarTarefa && !forcarTrabalho && _r(r'\b(gastei|gasto|paguei|comprei)\b').hasMatch(s);
  final ehRecebi = !forcarTarefa && _r(r'\b(recebi|caiu|entrou|ganhei)\b').hasMatch(s) && !ehTrabalho;
  // "até às 17" é prazo de tarefa, não horário de compromisso.
  final prazo = _r(r'\baté\s+(?:as|às|a)?\s*\d').hasMatch(s);
  final ehTarefa = forcarTarefa ||
      _r(r'\b(tarefa|tarefas)\b').hasMatch(s) ||
      prazo ||
      preferirTarefa ||
      (_r(r'\b(preciso|lembrar de|lista)\b').hasMatch(s) && horas.isEmpty);

  if (ehGasto) {
    final v = _valorApos(s, r'(gastei|gasto|paguei|comprei|de|por)') ?? _qualquerValor(s) ?? 0;
    final desc = _descricaoGasto(s);
    final doTrabalho = _r(r'\b(gasolina|combustível|combustivel|pilha|pilhas|bateria|baterias|estacionamento|uber|pedágio|pedagio|do trabalho|no trabalho)\b').hasMatch(s);
    if (doTrabalho) {
      return Comando(Tipo.gastoTrabalho, {'desc': desc, 'valor': v, 'data': data ?? iso(now)});
    }
    return Comando(Tipo.gastoPessoal,
        {'desc': desc, 'cat': _categoria(s), 'valor': v, 'data': data ?? iso(now)});
  }

  if (ehRecebi) {
    final v = _qualquerValor(s) ?? 0;
    final m = _r(r'\b(?:de|do|da)\s+([a-zà-ú ]+?)(?:\s+(?:hoje|ontem|no valor|de \d)|[,.]|$)').firstMatch(s.trim());
    final desc = _r(r'\bpix\b').hasMatch(s)
        ? 'Pix${m != null ? ' de ${maiuscula(m[1]!.trim())}' : ''}'
        : maiuscula(m?[1]?.trim() ?? 'Recebimento');
    return Comando(Tipo.recebimento, {'desc': desc, 'valor': v, 'data': data ?? iso(now)});
  }

  if (ehTrabalho) {
    final cobrado = _valorApos(s, r'(receber|recebo|cobrei|cobrar|cobro|cobrando|ganhar|valor de)');
    final freela = _valorApos(s, r'(pagar|pago|pagando)') ??
        _valorAntes(s, r'(de|pro|para o|ao)\s+freela');
    final local = _r(r'\b(?:em|no|na)\s+(?!(?:segunda|terça|terca|quarta|quinta|sexta|sábado|sabado|domingo|dia|semana|hoje|amanhã|amanha)\b|próxim|proxim)([^,]+?)(?=,|\s+(?:começa|comeca|das|de \d|às|as \d|que|vou|e vou|no dia|dia|hoje|amanhã|amanha|depois|na |no |neste|nesse|próxim|proxim|segunda|terça|terca|quarta|quinta|sexta|sábado|sabado|domingo|\d)|$)')
        .firstMatch(s.substring(s.indexOf(_r(r'trabalho|job|fotografia|filmagem|casamento')).clamp(0, s.length)));
    final obs = _r(r'(?:o trabalho é|o trabalho vai ser|observaç(?:ão|ões)[:]?|obs[:]?)\s+(.+)$').firstMatch(s.trim());
    // "termina dia 9", "até o dia 9", "vai até amanhã" → data de término
    final corte = _r(r'\b(?:termina|terminando|acaba|vai até|vai ate|até o dia|ate o dia|até dia|ate dia|até a|até o)\b').firstMatch(s);
    String? dataFim;
    var dataIni = data;
    if (corte != null) {
      dataFim = _data(s.substring(corte.start), now);
      if (dataFim != null) dataIni = _data(s.substring(0, corte.start), now) ?? data;
    }
    final tipoJob = _r(r'\b(fotografia|filmagem|vídeo|video|casamento|ensaio)\b').firstMatch(s);
    var titulo = tipoJob != null ? maiuscula(tipoJob[1]!) : 'Trabalho';
    if (local != null) titulo = '$titulo - ${maiuscula(local[1]!.trim())}';
    return Comando(Tipo.trabalho, {
      'titulo': titulo,
      'local': local != null ? maiuscula(local[1]!.trim()) : '',
      'endereco': '',
      'data': dataIni ?? iso(now),
      'dataFim': dataFim ?? '',
      'inicio': horas.isNotEmpty ? horas[0] : '',
      'fim': horas.length > 1 ? horas[1] : '',
      'cobrado': cobrado ?? 0,
      'freela': freela ?? 0,
      'obs': obs != null ? maiuscula(obs[1]!.trim()) : '',
    });
  }

  final titulo = _limparTitulo(s);
  if (ehTarefa || (horas.isEmpty && data == null)) {
    return Comando(Tipo.tarefa, {
      'titulo': horas.isNotEmpty ? '$titulo ${prazo ? 'até' : 'às'} ${horas.last}' : titulo,
      'feita': false,
      'semana': iso(segunda(dataDe(data ?? iso(now)))),
      'data': data ?? iso(now),
      'hora': horas.isNotEmpty ? horas.last : '',
    });
  }
  return Comando(Tipo.compromisso,
      {'titulo': titulo, 'data': data ?? iso(now), 'hora': horas.isNotEmpty ? horas[0] : ''});
}

String? _data(String s, DateTime now) {
  final h = DateTime(now.year, now.month, now.day);
  if (_r(r'depois de amanhã|depois de amanha').hasMatch(s)) return iso(h.add(const Duration(days: 2)));
  if (_r(r'\bamanhã\b|\bamanha\b').hasMatch(s)) return iso(h.add(const Duration(days: 1)));
  if (_r(r'\bontem\b').hasMatch(s)) return iso(h.subtract(const Duration(days: 1)));
  if (_r(r'\bhoje\b').hasMatch(s)) return iso(h);
  final dm = _r(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b').firstMatch(s);
  if (dm != null) {
    var y = dm[3] != null ? int.parse(dm[3]!) : h.year;
    if (y < 100) y += 2000;
    var d = DateTime(y, int.parse(dm[2]!), int.parse(dm[1]!));
    if (dm[3] == null && d.isBefore(h)) d = DateTime(y + 1, d.month, d.day);
    return iso(d);
  }
  final dia = _r(r'\bdia (\d{1,2})(?: de ([a-zç]+))?').firstMatch(s);
  if (dia != null) {
    final n = int.parse(dia[1]!);
    var mes = dia[2] != null ? meses.indexOf(dia[2]!) + 1 : h.month;
    if (mes == 0) mes = h.month;
    var d = DateTime(h.year, mes, n);
    if (d.isBefore(h)) d = dia[2] != null ? DateTime(h.year + 1, mes, n) : DateTime(h.year, mes + 1, n);
    return iso(d);
  }
  for (final e in _semana.entries) {
    if (_r('\\b${e.key}(-feira)?\\b').hasMatch(s)) {
      var diff = (e.value - h.weekday) % 7;
      if (_r('(próxima|proxima|que vem)').hasMatch(s) && diff == 0) diff = 7;
      return iso(h.add(Duration(days: diff)));
    }
  }
  return null;
}

/// Encontra horários na ordem em que aparecem: "às 10", "10h30", "14:00",
/// "3 da tarde", "meio-dia". Devolve "HH:MM".
List<String> _horas(String s) {
  final out = <String>[];
  final r = _r(
      r'(?:\bàs\b|\bas\b|\bdas\b|\bdas\s|\bate\b|\baté\b|\bpara\b|\bpras\b|\bpelas\b)?\s*\b(\d{1,2})(?:(?::|h)(\d{2})|\s*h(?:oras?)?\b|\s+e meia)?(\s+da\s+(manhã|manha|tarde|noite))?|\bmeio[- ]dia\b');
  for (final m in r.allMatches(s)) {
    if (m[0]!.contains('meio')) {
      out.add('12:00');
      continue;
    }
    final txt = m[0]!;
    final temMarca = _r(r'às|\bas\b|das|até|ate|para|pras|pelas|h|:|da (manhã|manha|tarde|noite)|e meia').hasMatch(txt);
    if (!temMarca) continue;
    // ignora valores em dinheiro e datas
    final depois = s.substring(m.end);
    if (_r(r'^\s*(reais|real|mil|/|de freela|pro freela)').hasMatch(depois)) continue;
    var hh = int.parse(m[1]!);
    if (hh > 23) continue;
    var mm = m[2] != null ? int.parse(m[2]!) : (txt.contains('e meia') ? 30 : 0);
    final per = m[4];
    if ((per == 'tarde' || per == 'noite') && hh < 12) hh += 12;
    out.add('${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}');
  }
  return out;
}

final _valorRe = r'r?\$?\s*(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)\s*(?:reais|real|conto|contos)?';

double? _valorApos(String s, String gatilho) {
  final m = _r('\\b$gatilho\\b\\s+(?:de\\s+|uns\\s+|r\\\$\\s*)?$_valorRe').firstMatch(s);
  return m != null ? numero(m[m.groupCount]) : null;
}

double? _valorAntes(String s, String depois) {
  final m = _r('$_valorRe\\s+$depois').firstMatch(s);
  return m != null ? numero(m[1]) : null;
}

double? _qualquerValor(String s) {
  final m = _r(r'(?:r\$\s*)?(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)\s*(?:reais|real|conto|contos)')
          .firstMatch(s) ??
      _r(r'r\$\s*(\d+(?:[.,]\d+)?)').firstMatch(s) ??
      _r(r'\b(\d+(?:[.,]\d{1,2})?)\b').firstMatch(s);
  return m != null ? numero(m[1]) : null;
}

String _descricaoGasto(String s) {
  final m = _r(r'\b(?:com|em|no|na|de)\s+([a-zà-ú][a-zà-ú ]*?)(?=\s+(?:hoje|ontem|amanhã|no valor|por|de \d|\d)|[,.]|\s*$)')
      .firstMatch(s.trim());
  final m2 = _r(r'\bcomprei\s+(?:uma?\s+|o\s+|a\s+)?([a-zà-ú][a-zà-ú ]*?)(?=\s+(?:por|de \d|\d|hoje|ontem)|[,.]|\s*$)')
      .firstMatch(s.trim());
  final d = (m2?[1] ?? m?[1] ?? 'Gasto').trim();
  return maiuscula(d);
}

String _categoria(String s) {
  if (_r(r'mercado|supermercado|feira|açougue|padaria').hasMatch(s)) return 'Mercado';
  if (_r(r'energia|luz|água|agua|internet|aluguel|condomínio|condominio|conta|gás|gas\b|telefone').hasMatch(s)) return 'Contas da casa';
  if (_r(r'roupa|camisa|calça|calca|tênis|tenis|sapato').hasMatch(s)) return 'Roupa';
  if (_r(r'câmera|camera|lente|drone|tripé|tripe|microfone|computador|notebook|equipamento|flash|gimbal').hasMatch(s)) return 'Equipamentos';
  if (_r(r'cinema|bar|show|festa|passeio|saída|saida|viagem|balada').hasMatch(s)) return 'Diversão e saídas';
  if (_r(r'comida|almoço|almoco|janta|jantar|lanche|restaurante|ifood|pizza|café|cafe').hasMatch(s)) return 'Comida';
  return 'Outros';
}

String _limparTitulo(String s) {
  var t = s;
  final cortes = [
    r'\bna (minha )?agenda\b',
    r'\b(coloque|coloca|colocar|bota|bote|marque|marca|marcar|anote|anota|anotar|adicione|adiciona|adicionar|agende|agendar|agenda|crie|cria|criar|lembre|lembrar)\b( me\b)?( de\b)?', r'\bnas? tarefas?( da semana)?\b', r'\bpra mim\b', r'\bpara mim\b',
    r'\buma tarefa\b', r'\btarefa\b', r'\bum compromisso\b', r'\bcompromisso\b', r'\bpreciso\b',
    r'\b(na|no|nesta|nessa|na próxima|no próximo)?\s*(segunda|terça|terca|quarta|quinta|sexta)(-feira)?( que vem)?\b',
    r'\b(no|neste|nesse)?\s*(sábado|sabado|domingo)( que vem)?\b',
    r'\b(depois de )?(amanhã|amanha)\b', r'\bhoje\b', r'\bdia \d{1,2}( de [a-zç]+)?\b', r'\b\d{1,2}/\d{1,2}(/\d{2,4})?\b',
    r'\b(às|as|ao|pelas)?\s*\d{1,2}((:|h)\d{2}|\s*h(oras?)?\b|\s+e meia)?(\s+da\s+(manhã|manha|tarde|noite))?',
    r'\b(ao )?meio[- ]dia\b', r'\bda (manhã|manha|tarde|noite)\b',
  ];
  for (final c in cortes) {
    t = t.replaceAll(_r(c), ' ');
  }
  t = t.replaceAll(_r(r'\baté\b'), ' ');
  t = t.replaceAll(_r(r'[,.!:;]'), ' ').replaceAll(_r(r'\s+'), ' ').trim();
  t = t.replaceAll(_r(r'^(de|que|o|a|para|pra|um|uma)\s+'), '');
  t = t.replaceAll(_r(r'\s+(às|as|de|no|na|em|e)$'), '');
  return maiuscula(t.isEmpty ? 'Compromisso' : t);
}

/// \b do JavaScript só entende letras sem acento; esta versão entende
/// "amanhã", "às", "sábado" etc. como palavras inteiras.
const _limite = r'(?:(?<![\p{L}\d])(?=[\p{L}\d])|(?<=[\p{L}\d])(?![\p{L}\d]))';
RegExp _r(String p) => RegExp(p.replaceAll(r'\b', _limite), unicode: true);

// Usados também pelos comandos fixos (comandos.dart).
RegExp rx(String p) => RegExp(p.replaceAll(r'\b', _limite), unicode: true, caseSensitive: false);
String? lerData(String s, DateTime agora) => _data(s.toLowerCase(), agora);
List<String> lerHoras(String s) => _horas(s.toLowerCase());
String categoriaDoGasto(String s) => _categoria(s.toLowerCase());
