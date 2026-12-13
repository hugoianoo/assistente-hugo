import 'package:material_ui/material_ui.dart';

import 'dados.dart';
import 'tema.dart';

// ---------- peças de tela reutilizadas ----------

class Cabecalho extends StatelessWidget {
  final String titulo;
  final List<Widget> acoes;
  const Cabecalho(this.titulo, {super.key, this.acoes = const []});
  @override
  Widget build(BuildContext context) {
    final estreito = MediaQuery.sizeOf(context).width < 600;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(titulo, style: estiloTitulo(estreito ? 28 : 36)),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: acoes),
        ],
      ),
    );
  }
}

class Paginador extends StatelessWidget {
  final String texto;
  final VoidCallback antes, depois;
  const Paginador(this.texto, this.antes, this.depois, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BotaoIcone(Icons.chevron_left, antes, 'Anterior'),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 130),
        child: Text(
          texto,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ),
      BotaoIcone(Icons.chevron_right, depois, 'Próximo'),
    ],
  );
}

class BotaoIcone extends StatelessWidget {
  final IconData icone;
  final VoidCallback? onTap;
  final String dica;
  final Color? cor, fundo;
  const BotaoIcone(this.icone, this.onTap, this.dica, {super.key, this.cor, this.fundo});
  @override
  Widget build(BuildContext context) => Tooltip(
    message: dica,
    child: Material(
      color: fundo ?? Cores.cartao,
      shape: CircleBorder(side: BorderSide(color: linhaFina, width: 0.8)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Icon(icone, size: 22, color: cor)),
      ),
    ),
  );
}

class Botao extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  final Color cor;
  const Botao(this.texto, this.onTap, {super.key, this.cor = Cores.destaque});
  @override
  Widget build(BuildContext context) {
    // "+ Trabalho" vira um botão com ícone de + e o texto "Trabalho"
    final mais = texto.startsWith('+ ');
    final rotulo = Text(mais ? texto.substring(2) : texto);
    final estilo = FilledButton.styleFrom(backgroundColor: cor, padding: EdgeInsets.fromLTRB(mais ? 14 : 20, 0, 20, 0));
    return mais
        ? FilledButton.icon(
            style: estilo,
            onPressed: onTap,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: rotulo,
          )
        : FilledButton(style: estilo, onPressed: onTap, child: rotulo);
  }
}

class Linha extends StatelessWidget {
  final Widget? esquerda, direita;
  final String titulo;
  final String? sub;
  final VoidCallback? onTap;
  final bool riscado;
  const Linha({
    super.key,
    this.esquerda,
    this.direita,
    required this.titulo,
    this.sub,
    this.onTap,
    this.riscado = false,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Cores.cartao,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: linhaFina, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                if (esquerda != null) ...[esquerda!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        titulo,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          decoration: riscado ? TextDecoration.lineThrough : null,
                          color: riscado ? Cores.apagado : Cores.texto,
                        ),
                      ),
                      if (sub != null && sub!.isNotEmpty)
                        Text(sub!, style: const TextStyle(fontSize: 13, color: Cores.apagado)),
                    ],
                  ),
                ),
                if (direita != null) ...[const SizedBox(width: 12), direita!],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Hora extends StatelessWidget {
  final String t;
  const Hora(this.t, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52,
    child: Text(
      t.isEmpty ? '—' : t,
      style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
    ),
  );
}

class Valor extends StatelessWidget {
  final double v;
  final Color cor;
  final String prefixo;
  final double tamanho;
  const Valor(this.v, this.cor, {super.key, this.prefixo = '', this.tamanho = 16});
  @override
  Widget build(BuildContext context) => Text(
    '$prefixo${reais(v)}',
    softWrap: false,
    style: TextStyle(
      color: cor,
      fontWeight: FontWeight.w600,
      fontSize: tamanho,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class Vazio extends StatelessWidget {
  final String texto;
  const Vazio(this.texto, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      border: Border.all(color: Cores.linha),
      borderRadius: BorderRadius.circular(16),
    ),
    alignment: Alignment.center,
    child: Text(texto, style: const TextStyle(color: Cores.apagado)),
  );
}

class Numero extends StatelessWidget {
  final String rotulo;
  final Widget valor;
  const Numero(this.rotulo, this.valor, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    decoration: BoxDecoration(
      color: Cores.cartao,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: linhaFina, width: 0.8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: const TextStyle(fontSize: 13, color: Cores.apagado)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: valor),
      ],
    ),
  );
}

class Grade extends StatelessWidget {
  final List<Widget> filhos;
  const Grade(this.filhos, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, k) {
      final col = k.maxWidth > 760 ? filhos.length : (k.maxWidth > 420 ? 2 : 1);
      final w = (k.maxWidth - 10 * (col - 1)) / col;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final f in filhos) SizedBox(width: w, child: f)],
      );
    },
  );
}

class Destaque extends StatelessWidget {
  final String rotulo;
  final double v;
  const Destaque(this.rotulo, this.v, {super.key});
  @override
  Widget build(BuildContext context) => Container(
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
        Text(rotulo, style: const TextStyle(fontSize: 17)),
        Valor(v, Cores.doSaldo(v), tamanho: 36),
      ],
    ),
  );
}

class Subtitulo extends StatelessWidget {
  final String t;
  final List<Widget> acoes;
  const Subtitulo(this.t, {super.key, this.acoes = const []});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Text(t, style: estiloTitulo(20)),
        Wrap(spacing: 8, runSpacing: 8, children: acoes),
      ],
    ),
  );
}

void aviso(BuildContext context, String msg, {VoidCallback? desfazer}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  // Some sozinho em 5 segundos (com botão, o Flutter deixaria na tela para sempre).
  // O Desfazer é um botão comum dentro do aviso: fecha o aviso e desfaz.
  m.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Expanded(child: Text(msg)),
          if (desfazer != null)
            TextButton(
              onPressed: () {
                m.hideCurrentSnackBar();
                desfazer();
              },
              style: TextButton.styleFrom(foregroundColor: Cores.destaque, visualDensity: VisualDensity.compact),
              child: const Text('Desfazer'),
            ),
        ],
      ),
      backgroundColor: Cores.cartao2,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 5),
      persist: false,
    ),
  );
}

Future<void> apagarComDesfazer(BuildContext context, String id) async {
  final antigo = await Dados.i.apagar(id);
  if (!context.mounted || antigo == null) return;
  aviso(context, 'Apagado.', desfazer: () => Dados.i.salvar(id, antigo));
}

/// Faz o filho piscar (usado nos alertas de choque de horário).
class Piscar extends StatefulWidget {
  final Widget child;
  const Piscar({super.key, required this.child});
  @override
  State<Piscar> createState() => _PiscarState();
}

class _PiscarState extends State<Piscar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: Tween(begin: 0.25, end: 1.0).animate(_c), child: widget.child);
}

/// Cor do choque: amarelo (pessoal × trabalho) ou vermelho (trabalho × trabalho).
Color corDoChoque(int nivel) => nivel >= 2 ? Cores.vermelho : Cores.amarelo;

/// Ícone de alerta piscando, com a cor do choque.
class AlertaChoque extends StatelessWidget {
  final int nivel;
  final double tamanho;
  const AlertaChoque(this.nivel, {super.key, this.tamanho = 20});
  @override
  Widget build(BuildContext context) => nivel == 0
      ? const SizedBox.shrink()
      : Piscar(
          child: Icon(Icons.warning_amber_rounded, size: tamanho, color: corDoChoque(nivel)),
        );
}

/// Texto curto dizendo com o que o item bate. Ex.: "Bate com: Vintage (21:00)".
String textoChoque(List<Item> com) =>
    'Bate com: ${com.map((o) {
      final h = o.hora;
      return h.isNotEmpty ? '${o.titulo} ($h)' : o.titulo;
    }).join(', ')}';
