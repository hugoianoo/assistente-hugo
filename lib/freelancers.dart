import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'dados.dart';
import 'mapas.dart';
import 'tema.dart';

// ======================= Freelancers =======================
//
// Cadastro: {t:'frl', nome, fone, funcao}
// No trabalho: 'freelas': [{id, nome, valor}] e 'freela' = soma (para o Financeiro).

List<Item> freelancersCadastrados() =>
    Dados.i.doTipo(Tipo.freelancer)..sort((a, b) => a.txt('nome').toLowerCase().compareTo(b.txt('nome').toLowerCase()));

/// Só os números, com 55 na frente quando faltar.
String foneWhats(String fone) {
  var n = fone.replaceAll(RegExp(r'\D'), '');
  if (n.startsWith('0')) n = n.substring(1);
  if (n.length == 10 || n.length == 11) n = '55$n';
  return n;
}

String _data(String s) {
  final d = dataDe(s);
  return '${maiuscula(diasLongos[d.weekday - 1])}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Texto do resumo que vai para o freelancer.
String resumoParaFreela(Map<String, dynamic> job, double valor, {Destino? destino}) {
  String t(String k) => (job[k] ?? '').toString().trim();
  final b = StringBuffer('*${t('titulo').isEmpty ? 'Trabalho' : t('titulo')}*\n');
  // Endereço escrito aparece; link de mapa vira as linhas do Waze e do Google Maps.
  final endereco = ehLink(t('endereco')) ? '' : t('endereco');
  if (t('local').isNotEmpty || endereco.isNotEmpty) {
    final partes = [t('local'), endereco].where((e) => e.isNotEmpty).join(' — ');
    b.writeln('• Local: $partes');
  }
  if (t('data').isNotEmpty) {
    final fim = t('dataFim');
    b.writeln(
      fim.isNotEmpty && fim != t('data')
          ? '• Dia: ${_data(t('data'))} até ${_data(fim)}'
          : '• Dia: ${_data(t('data'))}',
    );
  }
  if (t('inicio').isNotEmpty) b.writeln('• Começa: ${t('inicio')}');
  if (t('fim').isNotEmpty) b.writeln('• Termina: ${t('fim')}');
  if (valor > 0) b.writeln('• Valor: ${reais(valor)}');
  final d = destino ?? lerDestino(t('endereco'), local: t('local'));
  if (!d.vazio && (t('endereco').isNotEmpty || t('local').isNotEmpty)) {
    b.writeln('\n• Waze: ${d.linkWaze}');
    b.writeln('• Google Maps: ${d.linkMaps}');
  }
  if (t('obs').isNotEmpty) b.write('\nObs.: ${t('obs')}');
  return b.toString().trim();
}

Future<bool> abrirWhatsApp(String fone, String texto) {
  final n = foneWhats(fone);
  final uri = Uri.parse('https://wa.me/$n?text=${Uri.encodeComponent(texto)}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Depois de salvar o trabalho: um botão por freelancer para abrir o WhatsApp
/// com o resumo (o WhatsApp não deixa mandar sozinho: aperta Enviar em cada um).
Future<void> mandarResumoFreelas(BuildContext context, Map<String, dynamic> job) async {
  final lista = (job['freelas'] as List?)?.cast<Map>() ?? const [];
  if (lista.isEmpty) return;
  final enviados = <int>{};
  // Link curto do Google Maps: descobre o lugar antes de montar a mensagem.
  final destino = await acharDestino((job['endereco'] ?? '').toString(), local: (job['local'] ?? '').toString());
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: const Text('Mandar resumo no WhatsApp'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Toque em cada um. O WhatsApp abre com a mensagem pronta, é só apertar Enviar.',
                style: TextStyle(color: Cores.apagado, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < lista.length; i++)
                Builder(
                  builder: (_) {
                    final f = lista[i];
                    final cad = Dados.i.pegar((f['id'] ?? '').toString());
                    final fone = cad?.txt('fone') ?? '';
                    final nome = (f['nome'] ?? '').toString();
                    final valor = numero(f['valor']);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              valor > 0 ? '$nome · ${reais(valor)}' : nome,
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                          if (fone.isEmpty)
                            const Text('sem WhatsApp', style: TextStyle(color: Cores.apagado, fontSize: 13))
                          else
                            FilledButton.icon(
                              style: enviados.contains(i)
                                  ? FilledButton.styleFrom(backgroundColor: Cores.cartao2, foregroundColor: Cores.texto)
                                  : null,
                              onPressed: () async {
                                await abrirWhatsApp(fone, resumoParaFreela(job, valor, destino: destino));
                                mudar(() => enviados.add(i));
                              },
                              icon: Icon(enviados.contains(i) ? Icons.check_rounded : Icons.send_rounded, size: 18),
                              label: Text(enviados.contains(i) ? 'Aberto' : 'Mandar'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(enviados.length == lista.length ? 'Pronto' : 'Fechar'),
          ),
        ],
      ),
    ),
  );
}

/// Cadastrar ou editar um freelancer. Devolve o id salvo (ou null).
Future<String?> editarFreelancer(BuildContext context, [Item? f]) async {
  final nome = TextEditingController(text: f?.txt('nome') ?? '');
  final fone = TextEditingController(text: f?.txt('fone') ?? '');
  final funcao = TextEditingController(text: f?.txt('funcao') ?? '');
  String? erro;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: Text(f == null ? 'Novo freelancer' : 'Editar freelancer'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: f == null,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Nome', errorText: erro),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: fone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'WhatsApp (com DDD)', hintText: '(31) 99999-9999'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: funcao,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Função (opcional)',
                  hintText: 'Freela, ajudante, segunda câmera…',
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (f != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, '_apagar'),
              child: const Text('Apagar', style: TextStyle(color: Cores.vermelho)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Cores.texto)),
          ),
          FilledButton(
            onPressed: () {
              if (nome.text.trim().isEmpty) {
                mudar(() => erro = 'Escreva o nome');
                return;
              }
              Navigator.pop(ctx, 'ok');
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (r == null) return null;
  if (r == '_apagar') {
    await Dados.i.apagar(f!.id);
    return null;
  }
  final id = f?.id ?? Dados.novoId();
  await Dados.i.salvar(id, {
    't': Tipo.freelancer,
    'nome': maiuscula(nome.text.trim()),
    'fone': fone.text.trim(),
    'funcao': funcao.text.trim(),
  });
  return id;
}

/// Parte do formulário do trabalho: check "Tem freelance", lista dos
/// cadastrados para marcar, valor de cada um e "+ Cadastrar freelancer".
class EscolhaFreelas extends StatefulWidget {
  /// Freelas já escolhidos no trabalho (id → valor).
  final Map<String, double> iniciais;

  /// Valor antigo sem nome (trabalhos de antes do cadastro).
  final double semNome;
  final void Function(Map<String, double> escolhidos, double semNome) aoMudar;
  const EscolhaFreelas({super.key, required this.iniciais, required this.semNome, required this.aoMudar});
  @override
  State<EscolhaFreelas> createState() => _EscolhaFreelasState();
}

class _EscolhaFreelasState extends State<EscolhaFreelas> {
  late bool _tem;
  late final Map<String, double> _escolhidos = {...widget.iniciais};
  final _valores = <String, TextEditingController>{};
  late final _semNome = TextEditingController(
    text: widget.semNome > 0 ? widget.semNome.toStringAsFixed(2).replaceAll('.', ',') : '',
  );

  @override
  void initState() {
    super.initState();
    _tem = widget.iniciais.isNotEmpty || widget.semNome > 0;
    for (final e in widget.iniciais.entries) {
      _valores[e.key] = TextEditingController(text: e.value > 0 ? e.value.toStringAsFixed(2).replaceAll('.', ',') : '');
    }
  }

  @override
  void dispose() {
    for (final c in _valores.values) {
      c.dispose();
    }
    _semNome.dispose();
    super.dispose();
  }

  void _avisar() {
    if (!_tem) {
      widget.aoMudar({}, 0);
      return;
    }
    final m = <String, double>{for (final id in _escolhidos.keys) id: numero(_valores[id]?.text ?? '')};
    widget.aoMudar(m, numero(_semNome.text));
  }

  Future<void> _novo() async {
    final id = await editarFreelancer(context);
    if (id == null || !mounted) return;
    setState(() {
      _escolhidos[id] = 0;
      _valores[id] = TextEditingController();
    });
    _avisar();
  }

  @override
  Widget build(BuildContext context) {
    final todos = freelancersCadastrados();
    final total =
        _escolhidos.keys.fold<double>(0, (s, id) => s + numero(_valores[id]?.text ?? '')) + numero(_semNome.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            value: _tem,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Tem freelance'),
            subtitle: _tem && total > 0 ? Text('Total: ${reais(total)}') : null,
            onChanged: (v) {
              setState(() => _tem = v ?? false);
              _avisar();
            },
          ),
          if (_tem) ...[
            if (todos.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'Nenhum freelancer cadastrado ainda.',
                  style: TextStyle(color: Cores.apagado, fontSize: 13),
                ),
              ),
            for (final f in todos)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Checkbox(
                      value: _escolhidos.containsKey(f.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _escolhidos[f.id] = 0;
                            _valores[f.id] ??= TextEditingController();
                          } else {
                            _escolhidos.remove(f.id);
                          }
                        });
                        _avisar();
                      },
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          await editarFreelancer(context, f);
                          if (mounted) setState(() {});
                        },
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: f.txt('nome')),
                              if (f.txt('funcao').isNotEmpty)
                                TextSpan(
                                  text: '  ${f.txt('funcao')}',
                                  style: const TextStyle(color: Cores.apagado, fontSize: 12.5),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_escolhidos.containsKey(f.id))
                      SizedBox(
                        width: 130,
                        child: TextField(
                          controller: _valores[f.id],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Valor', prefixText: 'R\$ ', isDense: true),
                          onChanged: (_) {
                            setState(() {});
                            _avisar();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            if (widget.semNome > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 12),
                child: TextField(
                  controller: _semNome,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Outro valor (sem nome)',
                    prefixText: 'R\$ ',
                    isDense: true,
                  ),
                  onChanged: (_) {
                    setState(() {});
                    _avisar();
                  },
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _novo,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Cadastrar freelancer'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
