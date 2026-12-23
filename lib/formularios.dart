import 'package:material_ui/material_ui.dart';

import 'comum.dart';
import 'dados.dart';
import 'freelancers.dart';
import 'mapas.dart';
import 'tema.dart';

enum TipoCampo { texto, data, dataOpcional, hora, dinheiro, longo, categoria, endereco }

class Campo {
  final String chave, rotulo;
  final TipoCampo tipo;
  final bool obrigatorio;
  const Campo(this.chave, this.rotulo, [this.tipo = TipoCampo.texto, this.obrigatorio = false]);
}

const camposDe = <String, List<Campo>>{
  Tipo.compromisso: [
    Campo('titulo', 'O que é', TipoCampo.texto, true),
    Campo('data', 'Data de início', TipoCampo.data, true),
    Campo('hora', 'Hora de início', TipoCampo.hora),
    Campo('dataFim', 'Data de término', TipoCampo.data),
    Campo('fim', 'Hora de término', TipoCampo.hora),
  ],
  Tipo.tarefa: [
    Campo('titulo', 'Tarefa', TipoCampo.texto, true),
    Campo('data', 'Dia', TipoCampo.data),
    Campo('hora', 'Horário (opcional — com horário, o celular avisa antes)', TipoCampo.hora),
  ],
  Tipo.trabalho: [
    Campo('titulo', 'Trabalho (ex.: ensaio, casamento)', TipoCampo.texto, true),
    Campo('local', 'Local'),
    Campo('endereco', 'Endereço, link do Google Maps ou do Waze', TipoCampo.endereco),
    Campo('data', 'Data de início', TipoCampo.data, true),
    Campo('inicio', 'Hora de início', TipoCampo.hora),
    Campo('dataFim', 'Data de término', TipoCampo.data),
    Campo('fim', 'Hora de término', TipoCampo.hora),
    Campo('entrega', 'Data de entrega (opcional)', TipoCampo.dataOpcional),
    Campo('entregaHora', 'Horário de entrega', TipoCampo.hora),
    Campo('cobrado', 'Quanto cobrei (R\$)', TipoCampo.dinheiro),
    Campo('freela', 'Quanto pago de freelancer (R\$)', TipoCampo.dinheiro),
    Campo('obs', 'Observações', TipoCampo.longo),
  ],
  Tipo.gastoTrabalho: [
    Campo('desc', 'Gasto (gasolina, pilha, bateria…)', TipoCampo.texto, true),
    Campo('valor', 'Valor (R\$)', TipoCampo.dinheiro),
    Campo('data', 'Data', TipoCampo.data, true),
  ],
  Tipo.gastoPessoal: [
    Campo('desc', 'Com o quê', TipoCampo.texto, true),
    Campo('cat', 'Categoria', TipoCampo.categoria),
    Campo('valor', 'Valor (R\$)', TipoCampo.dinheiro),
    Campo('data', 'Data', TipoCampo.data, true),
  ],
  Tipo.recebimento: [
    Campo('desc', 'De onde veio (Pix, venda…)', TipoCampo.texto, true),
    Campo('valor', 'Valor (R\$)', TipoCampo.dinheiro),
    Campo('data', 'Data', TipoCampo.data, true),
  ],
};

const nomeDoTipo = {
  Tipo.compromisso: 'compromisso',
  Tipo.tarefa: 'tarefa',
  Tipo.trabalho: 'trabalho',
  Tipo.gastoTrabalho: 'gasto do trabalho',
  Tipo.gastoPessoal: 'gasto pessoal',
  Tipo.recebimento: 'recebimento',
};

/// Abre o formulário para criar ou editar. Com [id] edita; sem [id] cria
/// usando [iniciais] (vindos da voz ou do dia selecionado).
Future<void> editar(BuildContext context, String tipo, {String? id, Map<String, dynamic>? iniciais}) async {
  final atual = id != null ? Dados.i.pegar(id)?.d : null;
  final r = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _Formulario(tipo, {...?iniciais, ...?atual}, podeApagar: id != null),
  );
  if (r == null || !context.mounted) return;
  if (r['_apagar'] == true) {
    if (tipo == Tipo.trabalho) await Dados.i.apagar(idTarefaEntrega(id!));
    if (!context.mounted) return;
    await apagarComDesfazer(context, id!);
    return;
  }
  final d = {...?atual, ...?iniciais, ...r, 't': tipo};
  completarItem(tipo, d);
  final novoId = id ?? Dados.novoId();
  await Dados.i.salvar(novoId, d);
  if (tipo == Tipo.trabalho) await sincronizarEntrega(novoId);
  if (!context.mounted) return;
  final item = Dados.i.pegar(novoId);
  if (item != null) await avisarChoque(context, item);
  if (tipo == Tipo.trabalho && context.mounted) await mandarResumoFreelas(context, d);
}

/// Acerta o que depende dos outros campos: último dia, semana, criação.
void completarItem(String tipo, Map<String, dynamic> d) {
  if (tipo == Tipo.trabalho || tipo == Tipo.compromisso) {
    final ini = (d['data'] ?? '').toString();
    var fimDia = (d['dataFim'] ?? '').toString();
    if (fimDia.compareTo(ini) < 0) fimDia = ini;
    // Ex.: começa 22:00 e termina 05:00 no "mesmo dia" → termina no dia seguinte.
    final hi = (d['inicio'] ?? d['hora'] ?? '').toString(), hf = (d['fim'] ?? '').toString();
    if (fimDia == ini && hi.isNotEmpty && hf.isNotEmpty && hf.compareTo(hi) < 0) {
      final x = dataDe(ini);
      fimDia = iso(DateTime(x.year, x.month, x.day + 1));
    }
    d['dataFim'] = fimDia;
  }
  if (tipo == Tipo.tarefa) {
    d['feita'] ??= false;
    final dia = (d['data'] ?? '').toString();
    d['semana'] = dia.isNotEmpty ? iso(segunda(dataDe(dia))) : (d['semana'] ?? iso(segunda(DateTime.now())));
    d['criado'] ??= DateTime.now().millisecondsSinceEpoch;
  }
}

/// Depois de salvar: se bater com outro horário, mostra o alerta piscando.
Future<void> avisarChoque(BuildContext context, Item item) async {
  final (nivel, com) = Dados.i.choque(item);
  if (nivel == 0) return;
  final cor = corDoChoque(nivel);
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: cor, width: 1.5),
      ),
      title: Row(
        children: [
          AlertaChoque(nivel, tamanho: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              nivel >= 2 ? 'Choque de trabalhos!' : 'Choque com a agenda pessoal',
              style: TextStyle(color: cor),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nivel >= 2
                ? 'Este trabalho bate com outro trabalho, ou tem menos de 1 hora entre eles. Veja com os clientes como resolver.'
                : 'Um compromisso pessoal bate com um trabalho, ou tem menos de 1 hora entre eles. Talvez dê para mudar o compromisso.',
          ),
          const SizedBox(height: 12),
          Text(textoChoque(com), style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendi'))],
    ),
  );
}

class _Formulario extends StatefulWidget {
  final String tipo;
  final Map<String, dynamic> valores;
  final bool podeApagar;
  const _Formulario(this.tipo, this.valores, {this.podeApagar = false});
  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late String _categoria;
  // Trabalho: freelancers escolhidos (id → valor) e valor antigo sem nome.
  final _freelas = <String, double>{};
  double _freelaOutro = 0;

  List<Campo> get _campos => camposDe[widget.tipo]!;

  @override
  void initState() {
    super.initState();
    _c = {for (final f in _campos) f.chave: TextEditingController(text: _textoInicial(f))};
    final cat = widget.valores['cat']?.toString();
    _categoria = categorias.contains(cat) ? cat! : 'Outros';
    if (widget.tipo == Tipo.trabalho) {
      final lista = (widget.valores['freelas'] as List?)?.cast<Map>() ?? const [];
      for (final f in lista) {
        if (Dados.i.pegar((f['id'] ?? '').toString()) != null) _freelas[f['id'].toString()] = numero(f['valor']);
      }
      _freelaOutro = widget.valores.containsKey('freelaOutro')
          ? numero(widget.valores['freelaOutro'])
          : (lista.isEmpty ? numero(widget.valores['freela']) : 0);
    }
  }

  String _textoInicial(Campo f) {
    final v = widget.valores[f.chave];
    if (f.tipo == TipoCampo.dataOpcional) return (v ?? '').toString();
    if (f.tipo == TipoCampo.dinheiro) {
      final n = numero(v);
      return n == 0 ? '' : n.toStringAsFixed(2).replaceAll('.', ',');
    }
    if (f.chave == 'dataFim' && (v == null || v.toString().compareTo((widget.valores['data'] ?? '').toString()) < 0)) {
      // sem data de término: termina no mesmo dia em que começa
      final ini = (widget.valores['data'] ?? '').toString();
      return ini.isNotEmpty ? ini : hoje();
    }
    if (f.tipo == TipoCampo.data && (v == null || v.toString().isEmpty)) {
      // tarefa de outra semana: começa na segunda daquela semana
      final sem = (widget.valores['semana'] ?? '').toString();
      if (sem.isNotEmpty && sem != iso(segunda(DateTime.now()))) return sem;
      return hoje();
    }
    return (v ?? '').toString();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _escolherData(TextEditingController c) async {
    final d = await showDatePicker(
      context: context,
      initialDate: c.text.isEmpty ? DateTime.now() : dataDe(c.text),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (d != null) setState(() => c.text = iso(d));
  }

  Future<void> _escolherHora(TextEditingController c) async {
    final p = c.text.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: p.length == 2
          ? TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: int.tryParse(p[1]) ?? 0)
          : const TimeOfDay(hour: 9, minute: 0),
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!),
    );
    if (t != null) {
      setState(() => c.text = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
  }

  Widget _campo(Campo f) {
    final c = _c[f.chave]!;
    if (widget.tipo == Tipo.trabalho && f.chave == 'freela') {
      return EscolhaFreelas(
        iniciais: _freelas,
        semNome: _freelaOutro,
        aoMudar: (m, outro) {
          _freelas
            ..clear()
            ..addAll(m);
          _freelaOutro = outro;
        },
      );
    }
    Widget w;
    switch (f.tipo) {
      case TipoCampo.categoria:
        w = DropdownButtonFormField<String>(
          initialValue: _categoria,
          decoration: InputDecoration(labelText: f.rotulo),
          dropdownColor: Cores.cartao,
          items: [for (final k in categorias) DropdownMenuItem(value: k, child: Text(k))],
          onChanged: (v) => setState(() => _categoria = v ?? 'Outros'),
        );
      case TipoCampo.data:
        // Campo de data: um toque abre o calendário; mostra "Sexta, 11/12/2026".
        final d = dataDe(c.text);
        w = InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _escolherData(c),
          child: InputDecorator(
            decoration: InputDecoration(labelText: f.rotulo, suffixIcon: const Icon(Icons.calendar_today, size: 18)),
            child: Text(
              '${diasLongos[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
            ),
          ),
        );
      case TipoCampo.dataOpcional:
        final vazio = c.text.isEmpty;
        final d = vazio ? DateTime.now() : dataDe(c.text);
        w = InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _escolherData(c),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: f.rotulo,
              suffixIcon: vazio
                  ? const Icon(Icons.calendar_today, size: 18)
                  : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(c.clear)),
            ),
            child: Text(
              vazio
                  ? 'Sem data'
                  : '${diasLongos[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
              style: vazio ? const TextStyle(color: Cores.apagado) : null,
            ),
          ),
        );
      case TipoCampo.endereco:
        w = TextFormField(
          controller: c,
          decoration: InputDecoration(
            labelText: f.rotulo,
            suffixIcon: IconButton(
              tooltip: 'Abrir a rota no Waze',
              icon: const Icon(Icons.navigation_rounded, size: 20, color: Cores.destaque),
              onPressed: () async {
                final ok = await abrirNoWaze(c.text, local: _c['local']?.text ?? '');
                if (!ok && mounted) aviso(context, 'Escreva o endereço ou cole o link do mapa.');
              },
            ),
          ),
        );
      case TipoCampo.hora:
        w = TextFormField(
          controller: c,
          readOnly: true,
          decoration: InputDecoration(
            labelText: f.rotulo,
            suffixIcon: c.text.isEmpty
                ? const Icon(Icons.schedule, size: 18)
                : IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(c.clear)),
          ),
          onTap: () => _escolherHora(c),
        );
      case TipoCampo.dinheiro:
        w = TextFormField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: f.rotulo, prefixText: 'R\$ '),
        );
      case TipoCampo.longo:
        w = TextFormField(
          controller: c,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(labelText: f.rotulo),
        );
      case TipoCampo.texto:
        w = TextFormField(
          controller: c,
          autofocus: f == _campos.first && c.text.isEmpty,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: f.rotulo),
          validator: f.obrigatorio ? (v) => (v ?? '').trim().isEmpty ? 'Preencha este campo' : null : null,
        );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: w);
  }

  void _salvar() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final r = <String, dynamic>{};
    for (final f in _campos) {
      final t = _c[f.chave]!.text.trim();
      r[f.chave] = switch (f.tipo) {
        TipoCampo.dinheiro => numero(t),
        TipoCampo.categoria => _categoria,
        _ => t,
      };
    }
    if (widget.tipo == Tipo.trabalho) {
      r['freelas'] = [
        for (final e in _freelas.entries)
          {'id': e.key, 'nome': Dados.i.pegar(e.key)?.txt('nome') ?? '', 'valor': e.value},
      ];
      r['freelaOutro'] = _freelaOutro;
      r['freela'] = _freelas.values.fold<double>(0, (a, b) => a + b) + _freelaOutro;
    }
    Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final novo = !widget.podeApagar;
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Cores.linha),
      ),
      title: Text('${novo ? 'Novo' : 'Editar'} ${nomeDoTipo[widget.tipo]}'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [for (final f in _campos) _campo(f)]),
          ),
        ),
      ),
      actions: [
        if (!novo)
          TextButton(
            onPressed: () => Navigator.pop(context, {'_apagar': true}),
            child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Cores.texto)),
        ),
        FilledButton(onPressed: _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

// ======================= Entrega do trabalho → tarefa =======================

String idTarefaEntrega(String jobId) => 'entrega_$jobId';

/// Cria, muda ou tira a tarefa "Entregar: ..." do trabalho.
/// Só aparece em Tarefas (a Agenda do mês não mostra tarefas).
Future<void> sincronizarEntrega(String jobId) async {
  final j = Dados.i.pegar(jobId);
  final tid = idTarefaEntrega(jobId);
  final atual = Dados.i.pegar(tid);
  final dia = j?.txt('entrega') ?? '';
  if (j == null || dia.isEmpty) {
    if (atual != null) await Dados.i.apagar(tid);
    return;
  }
  final novo = tarefaDeEntrega(j, atual);
  if (atual == null ||
      atual.titulo != novo['titulo'] ||
      atual.txt('data') != dia ||
      atual.txt('hora') != novo['hora']) {
    await Dados.i.salvar(tid, novo);
  }
}

/// A tarefa "Entregar: ..." de um trabalho que tem data de entrega.
Map<String, dynamic> tarefaDeEntrega(Item j, Item? atual) {
  final dia = j.txt('entrega');
  final hora = j.txt('entregaHora');
  return {
    't': Tipo.tarefa,
    'titulo': 'Entregar: ${j.titulo}${hora.isNotEmpty ? ' até $hora' : ''}',
    'data': dia,
    'hora': hora,
    'semana': iso(segunda(dataDe(dia))),
    'feita': atual?.d['feita'] ?? false,
    'criado': atual?.d['criado'] ?? DateTime.now().millisecondsSinceEpoch,
    'trabalho': j.id,
  };
}
