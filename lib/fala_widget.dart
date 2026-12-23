import 'comandos.dart';
import 'compras.dart' show itensDeMercado, pedidoDeMercado;
import 'dados.dart';
import 'formularios.dart' show completarItem, idTarefaEntrega, tarefaDeEntrega;
import 'tema.dart';
import 'voz.dart';

/// O que o microfone do widget entendeu.
class Fala {
  final String tipo;

  /// Registros para gravar: (id, dados). Vazio quando [falta] algo.
  final List<(String, Map<String, dynamic>)> itens;

  /// O que faltou dizer ("Faltou o dia."), ou null se está completo.
  final String? falta;

  /// Resumo para mostrar: título e detalhe.
  final String titulo, detalhe;
  const Fala(this.tipo, this.itens, {this.falta, this.titulo = '', this.detalhe = ''});
}

const _anotar = r'(?:adicionar|adiciona|adicione|anotar|anota|anote)';

/// O microfone só adiciona na aba aberta: aqui a frase vira um comando dela,
/// tenha a pessoa falado "adicionar trabalho" ou não.
Comando? comandoDaAba(String aba, String frase, {DateTime? agora}) {
  final tipo = switch (aba) {
    'trabalhos' => Tipo.trabalho,
    'mercado' => Tipo.mercado,
    _ => Tipo.tarefa,
  };
  final direto = entenderComando(frase, agora: agora);
  if (direto?.tipo == tipo) return direto;
  final resto = frase.trim().replaceFirst(rx('^$_anotar\\s+'), '');
  if (tipo == Tipo.mercado) return Comando(tipo, {'texto': pedidoDeMercado(frase) ?? resto});
  return entenderComando('adicionar ${tipo == Tipo.trabalho ? 'trabalho' : 'tarefa'} $resto', agora: agora);
}

/// Transforma a frase nos registros da [aba]. O [id] vem do aparelho, para
/// a mesma fala nunca ser gravada duas vezes.
Fala lerFala(String aba, String frase, String id, {DateTime? agora}) {
  final now = agora ?? DateTime.now();
  if (aba == 'notas') {
    final texto = maiuscula(
      frase.trim().replaceFirst(rx('^$_anotar\\s+(?:(?:uma|na|nas|em)\\s+)?(?:nova\\s+)?notas?\\b[\\s,:.;-]*'), ''),
    );
    if (texto.isEmpty) return const Fala(Tipo.nota, [], falta: 'Faltou dizer a nota.');
    final d = {
      't': Tipo.nota,
      'texto': texto,
      'nome': '',
      'oculta': false,
      'ordem': now.millisecondsSinceEpoch,
      'data': iso(now),
    };
    return Fala(Tipo.nota, [(id, d)], titulo: 'Nota adicionada', detalhe: texto);
  }

  final cmd = comandoDaAba(aba, frase, agora: now)!;
  final c = cmd.campos;
  if (cmd.tipo == Tipo.mercado) {
    final l = itensDeMercado(c['texto'] as String);
    if (l.isEmpty) return const Fala(Tipo.mercado, [], falta: 'Faltou dizer os itens.');
    return Fala(
      Tipo.mercado,
      [for (final (k, d) in l.indexed) ('${id}_$k', d)],
      titulo: 'Na lista do mercado',
      detalhe: l.map((d) => d['titulo']).join(', '),
    );
  }

  final nome = (c['titulo'] ?? '').toString();
  if (cmd.tipo == Tipo.trabalho) {
    final falta = [if (nome.isEmpty) 'o nome', if (!falouDia(frase)) 'o dia'];
    if (falta.isNotEmpty) {
      return Fala(cmd.tipo, const [], falta: 'Faltou ${falta.join(' e ')} do trabalho.', titulo: nome);
    }
  } else if (nome.isEmpty) {
    return Fala(cmd.tipo, const [], falta: 'Faltou dizer a tarefa.');
  }
  final d = {...c, 't': cmd.tipo};
  completarItem(cmd.tipo, d);
  final j = Item(id, d);
  return Fala(
    cmd.tipo,
    [
      (id, d),
      if (cmd.tipo == Tipo.trabalho && j.txt('entrega').isNotEmpty) (idTarefaEntrega(id), tarefaDeEntrega(j, null)),
    ],
    titulo: nome,
    detalhe: '',
  );
}
