import 'package:material_ui/material_ui.dart';

import 'cartao.dart';
import 'comum.dart';
import 'dados.dart';
import 'tema.dart';

// ======================= Categorias do mercado =======================

/// Ordem em que as seções aparecem na lista.
const secoesMercado = ['Hortifrúti', 'Carnes e frios', 'Comida', 'Bebidas', 'Limpeza', 'Higiene', 'Outros'];

const _palavras = <String, List<String>>{
  'Hortifrúti': [
    'tomate',
    'alface',
    'cebola',
    'alho',
    'batata',
    'cenoura',
    'banana',
    'maca',
    'laranja',
    'limao',
    'mamao',
    'melancia',
    'melao',
    'uva',
    'morango',
    'abacaxi',
    'manga',
    'pera',
    'kiwi',
    'abacate',
    'abobora',
    'abobrinha',
    'pepino',
    'pimentao',
    'brocolis',
    'couve',
    'repolho',
    'rucula',
    'agriao',
    'espinafre',
    'cheiro verde',
    'salsinha',
    'cebolinha',
    'coentro',
    'hortela',
    'manjericao',
    'beterraba',
    'mandioca',
    'aipim',
    'macaxeira',
    'inhame',
    'chuchu',
    'quiabo',
    'berinjela',
    'vagem',
    'milho verde',
    'gengibre',
    'fruta',
    'verdura',
    'legume',
    'goiaba',
    'maracuja',
    'tangerina',
    'mexerica',
    'ponkan',
    'coco',
    'ameixa',
    'pessego',
    'cogumelo',
    'champignon',
  ],
  'Carnes e frios': [
    'carne',
    'frango',
    'peito de frango',
    'coxa',
    'sobrecoxa',
    'file',
    'picanha',
    'alcatra',
    'patinho',
    'acem',
    'costela',
    'linguica',
    'salsicha',
    'bacon',
    'presunto',
    'mortadela',
    'salame',
    'peixe',
    'tilapia',
    'salmao',
    'atum fresco',
    'camarao',
    'hamburguer',
    'carne moida',
    'bife',
    'porco',
    'lombo',
    'peru',
    'queijo',
    'mussarela',
    'muçarela',
    'requeijao',
    'iogurte',
    'manteiga',
    'margarina',
    'ovo',
    'ovos',
    'leite',
    'nata',
    'creme de leite',
    'cream cheese',
    'ricota',
    'cottage',
    'frios',
    'peito de peru',
  ],
  'Comida': [
    'arroz',
    'feijao',
    'macarrao',
    'massa',
    'farinha',
    'acucar',
    'sal',
    'oleo',
    'azeite',
    'cafe',
    'pao',
    'biscoito',
    'bolacha',
    'bolo',
    'cereal',
    'aveia',
    'granola',
    'molho',
    'extrato',
    'atum',
    'sardinha',
    'milho',
    'ervilha',
    'leite condensado',
    'chocolate',
    'achocolatado',
    'nescau',
    'toddy',
    'fuba',
    'tapioca',
    'goma',
    'polvilho',
    'vinagre',
    'tempero',
    'pimenta',
    'oregano',
    'caldo',
    'maionese',
    'ketchup',
    'mostarda',
    'geleia',
    'mel',
    'amendoim',
    'castanha',
    'pipoca',
    'salgadinho',
    'doce',
    'sorvete',
    'pizza',
    'lasanha',
    'congelado',
    'miojo',
    'lamen',
    'paes',
    'cuscuz',
    'granulado',
    'fermento',
    'gelatina',
    'pudim',
    'torrada',
    'farofa',
    'lentilha',
    'grao de bico',
    'chia',
    'linhaca',
    'whey',
    'paçoca',
    'pacoca',
    'bala',
    'chiclete',
    'racao',
  ],
  'Bebidas': [
    'agua',
    'refrigerante',
    'coca',
    'guarana',
    'suco',
    'cerveja',
    'vinho',
    'vodka',
    'whisky',
    'cachaca',
    'gin',
    'energetico',
    'cha',
    'agua de coco',
    'isotonico',
    'gatorade',
    'kombucha',
    'tonica',
    'refri',
  ],
  'Limpeza': [
    'detergente',
    'sabao',
    'sabao em po',
    'amaciante',
    'desinfetante',
    'agua sanitaria',
    'cloro',
    'alvejante',
    'esponja',
    'vassoura',
    'rodo',
    'pano',
    'saco de lixo',
    'lixo',
    'limpador',
    'multiuso',
    'veja',
    'lustra moveis',
    'inseticida',
    'repelente',
    'papel toalha',
    'guardanapo',
    'papel aluminio',
    'filme plastico',
    'luva',
    'balde',
    'tira manchas',
    'vanish',
    'omo',
    'ype',
    'bom ar',
    'odorizador',
    'pedra sanitaria',
    'lava loucas',
    'palha de aco',
    'bombril',
    'alcool',
    'cera',
    'prendedor',
    'filtro de cafe',
  ],
  'Higiene': [
    'papel higienico',
    'sabonete',
    'shampoo',
    'xampu',
    'condicionador',
    'pasta de dente',
    'creme dental',
    'escova de dente',
    'fio dental',
    'desodorante',
    'absorvente',
    'fralda',
    'lenco',
    'cotonete',
    'algodao',
    'aparelho de barbear',
    'barbeador',
    'gilete',
    'espuma de barbear',
    'hidratante',
    'protetor solar',
    'enxaguante',
    'listerine',
    'creme de cabelo',
    'gel',
    'perfume',
    'band aid',
    'curativo',
    'remedio',
    'dipirona',
  ],
};

String _sem(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i >= 0 ? para[i] : c);
  }
  return b.toString();
}

/// Adivinha a seção do mercado pelo nome. Ex.: "detergente" → Limpeza.
/// A palavra mais longa que bater ganha ("agua sanitaria" vence "agua").
String categoriaMercado(String item) {
  final s = ' ${_sem(item).replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()} ';
  String? melhor;
  var tam = 0;
  _palavras.forEach((cat, lista) {
    for (final p in lista) {
      final w = _sem(p);
      // aceita plural simples: "tomates", "ovos", "limões" → "limoes"
      final achou =
          s.contains(' $w ') ||
          s.contains(' ${w}s ') ||
          s.contains(' ${w}es ') ||
          (w.endsWith('ao') && s.contains(' ${w.substring(0, w.length - 2)}oes '));
      if (achou && w.length > tam) {
        melhor = cat;
        tam = w.length;
      }
    }
  });
  return melhor ?? 'Outros';
}

/// "arroz, feijão e detergente" → ["arroz", "feijão", "detergente"]
List<String> separarItens(String texto) => texto
    .split(RegExp(r',|;|\n|\s+e\s+', caseSensitive: false))
    .map((e) => e.trim().replaceAll(RegExp(r'[.!]+$'), ''))
    .where((e) => e.isNotEmpty)
    .map((e) => e[0].toUpperCase() + e.substring(1))
    .toList();

/// "coloca na lista do mercado arroz e feijão" → "arroz e feijão".
/// Devolve null se a frase não for para a lista do mercado.
String? pedidoDeMercado(String frase) {
  final s = frase.trim();
  final antes = RegExp(
    r'^(?:(?:coloca|coloque|adiciona|adicione|p[õo]e|bota|anota|inclui|inclua)\s+)?(?:na|a|à)?\s*lista\s+d[eo]\s+mercado\s*:?\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(s);
  if (antes != null) return antes.group(1);
  final depois = RegExp(
    r'^(?:(?:coloca|coloque|adiciona|adicione|p[õo]e|bota|anota|inclui|inclua)\s+)?(.+?)\s+(?:na|à)\s+lista\s+d[eo]\s+mercado[.!]?$',
    caseSensitive: false,
  ).firstMatch(s);
  return depois?.group(1);
}

/// Coloca itens na lista do mercado (usado também pela barra de falar).
void adicionarAoMercado(String texto) {
  for (final d in itensDeMercado(texto)) {
    Dados.i.salvar(null, d);
  }
}

/// "arroz e feijão" → os registros da lista, já com a seção de cada um.
List<Map<String, dynamic>> itensDeMercado(String texto) {
  final agora = DateTime.now().millisecondsSinceEpoch;
  return [
    for (final (k, nome) in separarItens(texto).indexed)
      {'t': Tipo.mercado, 'titulo': nome, 'cat': categoriaMercado(nome), 'feito': false, 'criado': agora + k},
  ];
}

EdgeInsets _pad(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  final h = w < 600 ? 16.0 : 40.0;
  return EdgeInsets.fromLTRB(h, 12, h, 100);
}

// ======================= Aba Mercado =======================
class TelaMercado extends StatefulWidget {
  const TelaMercado({super.key});
  @override
  State<TelaMercado> createState() => _TelaMercadoState();
}

class _TelaMercadoState extends State<TelaMercado> {
  final _item = TextEditingController();
  final _foco = FocusNode();
  final _valor = TextEditingController();

  @override
  void dispose() {
    _item.dispose();
    _foco.dispose();
    _valor.dispose();
    super.dispose();
  }

  void _adicionar() {
    if (_item.text.trim().isEmpty) return;
    adicionarAoMercado(_item.text);
    _item.clear();
    _foco.requestFocus();
  }

  Future<void> _feito(List<Item> riscados) async {
    if (riscados.isEmpty) {
      aviso(context, 'Marque o que você comprou antes de apertar Feito.');
      return;
    }
    final v = numero(_valor.text);
    String? pagamento;
    if (v > 0) {
      pagamento = await perguntarPagamento(context, 'Como você pagou ${reais(v)}?');
      if (pagamento == null) return;
      final itens = riscados.map((e) => e.titulo).join(', ');
      if (ehCartao(pagamento)) {
        // No cartão: vira compra na fatura (entra em Meus gastos quando pagar a fatura).
        await Dados.i.salvar(null, {
          't': Tipo.compraCartao,
          'titulo': 'Mercado',
          'valor': v,
          'parcelas': 1,
          'data': hoje(),
          'cartao': pagamento,
          'itens': itens,
        });
      } else {
        await Dados.i.salvar(null, {
          't': Tipo.gastoPessoal,
          'desc': 'Mercado',
          'cat': 'Mercado',
          'valor': v,
          'data': hoje(),
          'itens': itens,
          'pagamento': pagamento,
        });
      }
    }
    for (final r in riscados) {
      await Dados.i.apagar(r.id);
    }
    _valor.clear();
    if (!mounted) return;
    aviso(
      context,
      v <= 0
          ? 'Pronto! Itens comprados saíram da lista.'
          : (ehCartao(pagamento!)
                ? 'Pronto! ${reais(v)} foi para a fatura do ${nomePagamento(pagamento)}.'
                : 'Pronto! ${reais(v)} foi para Meus gastos.'),
    );
  }

  Future<void> _mudarCategoria(Item it) async {
    final c = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(it.titulo),
        children: [
          for (final s in secoesMercado)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, s),
              child: Text(s, style: TextStyle(color: s == it.txt('cat') ? Cores.destaque : null)),
            ),
        ],
      ),
    );
    if (c != null) Dados.i.salvar(it.id, {...it.d, 'cat': c});
  }

  @override
  Widget build(BuildContext context) {
    final itens = Dados.i.doTipo(Tipo.mercado)..sort((a, b) => numero(a.d['criado']).compareTo(numero(b.d['criado'])));
    final riscados = itens.where((e) => e.d['feito'] == true).toList();
    final porSecao = <String, List<Item>>{};
    for (final it in itens) {
      final c = secoesMercado.contains(it.txt('cat')) ? it.txt('cat') : 'Outros';
      porSecao.putIfAbsent(c, () => []).add(it);
    }

    return ListView(
      padding: _pad(context),
      children: [
        const Cabecalho('Lista de mercado'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _item,
                focusNode: _foco,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Adicionar (ex.: arroz, tomate e detergente)'),
                onSubmitted: (_) => _adicionar(),
              ),
            ),
            const SizedBox(width: 8),
            Botao('Adicionar', _adicionar),
          ],
        ),
        const SizedBox(height: 6),
        if (itens.isEmpty) ...[const SizedBox(height: 12), const Vazio('A lista está vazia.')],
        for (final s in secoesMercado)
          if (porSecao[s] != null) ...[
            Subtitulo('$s  ·  ${porSecao[s]!.length}'),
            for (final it in porSecao[s]!)
              Linha(
                esquerda: SizedBox(
                  width: 28,
                  child: Checkbox(
                    value: it.d['feito'] == true,
                    onChanged: (v) => Dados.i.salvar(it.id, {...it.d, 'feito': v ?? false}),
                  ),
                ),
                titulo: it.titulo,
                riscado: it.d['feito'] == true,
                onTap: () => Dados.i.salvar(it.id, {...it.d, 'feito': it.d['feito'] != true}),
                direita: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Mudar a seção',
                      icon: const Icon(Icons.swap_vert_rounded, color: Cores.apagado, size: 20),
                      onPressed: () => _mudarCategoria(it),
                    ),
                    IconButton(
                      tooltip: 'Apagar',
                      icon: const Icon(Icons.close, color: Cores.apagado, size: 20),
                      onPressed: () => apagarComDesfazer(context, it.id),
                    ),
                  ],
                ),
              ),
          ],
        if (itens.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 24),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Cores.cartao,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: linhaFina, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Saí do mercado', style: estiloTitulo(18)),
                const SizedBox(height: 4),
                Text(
                  '${riscados.length} de ${itens.length} itens comprados. Digite quanto gastou e aperte Feito.',
                  style: const TextStyle(color: Cores.apagado, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _valor,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(hintText: 'Quanto gastei (R\$)', prefixText: 'R\$ '),
                        onSubmitted: (_) => _feito(riscados),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => _feito(riscados),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Feito'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ======================= Aba Lista de desejos =======================
const categoriasDesejo = [
  'Roupas e calçados',
  'Eletrônicos',
  'Utensílios da casa',
  'Reparo da casa',
  'Trabalho',
  'Viagens',
  'Outros',
];

/// Categoria do gasto em "Meus gastos" quando um desejo é comprado.
String _gastoDoDesejo(String cat) => switch (cat) {
  'Roupas e calçados' => 'Roupa',
  'Eletrônicos' || 'Trabalho' => 'Equipamentos',
  'Viagens' => 'Diversão e saídas',
  'Reparo da casa' => 'Contas da casa',
  _ => 'Outros',
};

/// Botõezinhos para marcar a categoria.
class EscolhaCategoria extends StatelessWidget {
  final String? atual;
  final ValueChanged<String> aoEscolher;
  const EscolhaCategoria(this.atual, this.aoEscolher, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final c in categoriasDesejo)
        FilterChip(
          label: Text(c, style: const TextStyle(fontSize: 13)),
          selected: c == atual,
          showCheckmark: true,
          checkmarkColor: Cores.destaque,
          selectedColor: Cores.destaque.withValues(alpha: 0.18),
          side: BorderSide(color: c == atual ? Cores.destaque : linhaFina, width: 0.8),
          shape: const StadiumBorder(),
          onSelected: (_) => aoEscolher(c),
        ),
    ],
  );
}

/// Editar um desejo, ou criar um novo ([it] null) com os campos de [ini].
Future<void> editarDesejo(BuildContext context, Item? it, [Map<String, dynamic>? ini]) async {
  final v0 = it ?? Item('', ini ?? const {});
  final nome = TextEditingController(text: v0.titulo);
  final valor = TextEditingController(
    text: v0.valor('valor') > 0 ? v0.valor('valor').toStringAsFixed(2).replaceAll('.', ',') : '',
  );
  var cat = categoriasDesejo.contains(v0.txt('cat')) ? v0.txt('cat') : 'Outros';
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(it == null ? 'Novo desejo' : 'Editar desejo'),
      content: StatefulBuilder(
        builder: (ctx, mudar) => SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nome,
                decoration: const InputDecoration(labelText: 'O que é'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: valor,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor aproximado', prefixText: 'R\$ '),
              ),
              const SizedBox(height: 14),
              EscolhaCategoria(cat, (c) => mudar(() => cat = c)),
            ],
          ),
        ),
      ),
      actions: [
        if (it != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'apagar'),
            child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
          ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'salvar'), child: const Text('Salvar')),
      ],
    ),
  );
  if (!context.mounted) return;
  if (r == 'apagar') {
    await apagarComDesfazer(context, it!.id);
  } else if (r == 'salvar' && nome.text.trim().isNotEmpty) {
    await Dados.i.salvar(it?.id, {
      if (it == null) 'criado': DateTime.now().millisecondsSinceEpoch,
      ...?it?.d,
      't': Tipo.desejo,
      'titulo': maiuscula(nome.text.trim()),
      'valor': numero(valor.text),
      'cat': cat,
    });
  }
}

class TelaDesejos extends StatefulWidget {
  const TelaDesejos({super.key});
  @override
  State<TelaDesejos> createState() => _TelaDesejosState();
}

class _TelaDesejosState extends State<TelaDesejos> {
  final _nome = TextEditingController();
  final _valor = TextEditingController();
  final _foco = FocusNode();
  String? _cat;

  @override
  void dispose() {
    _nome.dispose();
    _valor.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _adicionar() {
    final n = _nome.text.trim();
    if (n.isEmpty) return;
    Dados.i.salvar(null, {
      't': Tipo.desejo,
      'titulo': n[0].toUpperCase() + n.substring(1),
      'valor': numero(_valor.text),
      'cat': _cat ?? 'Outros',
      'criado': DateTime.now().millisecondsSinceEpoch,
    });
    _nome.clear();
    _valor.clear();
    setState(() => _cat = null);
    _foco.requestFocus();
  }

  Future<double?> _perguntarValor(String titulo, String pergunta, double inicial, String botao) {
    final c = TextEditingController(text: inicial > 0 ? inicial.toStringAsFixed(2).replaceAll('.', ',') : '');
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pergunta, style: const TextStyle(color: Cores.apagado)),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(prefixText: 'R\$ '),
              onSubmitted: (_) => Navigator.pop(ctx, numero(c.text)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, numero(c.text)), child: Text(botao)),
        ],
      ),
    );
  }

  Future<void> _comprado(Item it) async {
    final v = await _perguntarValor(it.titulo, 'Quanto você pagou de verdade?', it.valor('valor'), 'Comprado');
    if (v == null) return;
    await Dados.i.salvar(null, {
      't': Tipo.gastoPessoal,
      'desc': it.titulo,
      'cat': _gastoDoDesejo(it.txt('cat')),
      'valor': v,
      'data': hoje(),
    });
    await Dados.i.apagar(it.id);
    if (!mounted) return;
    aviso(context, '${it.titulo}: ${reais(v)} foi para Meus gastos.');
  }

  @override
  Widget build(BuildContext context) {
    final itens = Dados.i.doTipo(Tipo.desejo)..sort((a, b) => numero(a.d['criado']).compareTo(numero(b.d['criado'])));
    final total = itens.fold<double>(0, (s, e) => s + e.valor('valor'));
    final porCat = <String, List<Item>>{};
    for (final it in itens) {
      final c = categoriasDesejo.contains(it.txt('cat')) ? it.txt('cat') : 'Outros';
      porCat.putIfAbsent(c, () => []).add(it);
    }
    final estreito = MediaQuery.sizeOf(context).width < 600;

    return ListView(
      padding: _pad(context),
      children: [
        const Cabecalho('Lista de desejos'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _nome,
                focusNode: _foco,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'O que você quer (ex.: tênis)'),
                onSubmitted: (_) => _adicionar(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: estreito ? 100 : 150,
              child: TextField(
                controller: _valor,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: 'Valor', prefixText: 'R\$ '),
                onSubmitted: (_) => _adicionar(),
              ),
            ),
            const SizedBox(width: 8),
            Botao(estreito ? '+' : 'Adicionar', _adicionar),
          ],
        ),
        const SizedBox(height: 10),
        EscolhaCategoria(_cat, (c) => setState(() => _cat = _cat == c ? null : c)),
        const SizedBox(height: 6),
        if (itens.isEmpty) ...[const SizedBox(height: 10), const Vazio('Nenhum desejo na lista ainda.')],
        for (final c in categoriasDesejo)
          if (porCat[c] != null) ...[
            Subtitulo(
              c,
              acoes: [
                Text(
                  reais(porCat[c]!.fold<double>(0, (s, e) => s + e.valor('valor'))),
                  style: const TextStyle(color: Cores.apagado),
                ),
              ],
            ),
            for (final it in porCat[c]!)
              Linha(
                titulo: it.titulo,
                onTap: () => editarDesejo(context, it),
                direita: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Valor(it.valor('valor'), Cores.texto),
                    const SizedBox(width: 12),
                    FilledButton.tonal(
                      onPressed: () => _comprado(it),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Comprado'),
                    ),
                  ],
                ),
              ),
          ],
        if (itens.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Cores.cartao2, Cores.cartao],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: linhaFina, width: 0.8),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(
                  'Total da lista (${itens.length} ${itens.length == 1 ? 'item' : 'itens'})',
                  style: const TextStyle(fontSize: 17),
                ),
                Valor(total, Cores.destaque, tamanho: 30),
              ],
            ),
          ),
      ],
    );
  }
}
