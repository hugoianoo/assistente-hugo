import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class Cores {
  static const fundo = Color(0xFF262624);
  static const lateral = Color(0xFF1F1E1D);
  static const cartao = Color(0xFF30302E);
  static const cartao2 = Color(0xFF3A3A37);
  static const linha = Color(0xFF454542);
  static const texto = Color(0xFFF5F4EF);
  static const apagado = Color(0xFFA6A49C);
  static const destaque = Color(0xFFD97757);
  static const vermelho = Color(0xFFEF6F6C);
  static const verde = Color(0xFF5FC27E);
  static const amarelo = Color(0xFFF2C14E);
  static const trabalho = Color(0xFF6AA3E8);

  /// Lucro/saldo: negativo vermelho, abaixo de R$ 1.000 amarelo, acima verde.
  static Color doSaldo(double v) => v < 0 ? vermelho : (v < 1000 ? amarelo : verde);
}

/// No Mac e no Windows a janela fica translúcida (fundo desfocado).
bool janelaTranslucida = false;

/// Fonte serifada dos títulos, no estilo do Claude.
TextStyle estiloTitulo(double tamanho) =>
    GoogleFonts.sourceSerif4(fontSize: tamanho, fontWeight: FontWeight.w500, height: 1.15, color: Cores.texto);

/// Linha fina e discreta usada em cartões e divisórias.
final linhaFina = Cores.linha.withValues(alpha: 0.45);

ThemeData temaEscuro() {
  final base = ThemeData.dark(useMaterial3: true);
  final texto = GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: Cores.texto, displayColor: Cores.texto);
  OutlineInputBorder borda(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c),
  );
  return base.copyWith(
    scaffoldBackgroundColor: janelaTranslucida ? Cores.fundo.withValues(alpha: 0.80) : Cores.fundo,
    textTheme: texto,
    colorScheme: const ColorScheme.dark(
      primary: Cores.destaque,
      onPrimary: Cores.lateral,
      surface: Cores.lateral,
      onSurface: Cores.texto,
      error: Cores.vermelho,
    ),
    cardColor: Cores.cartao,
    dividerColor: Cores.linha,
    dialogTheme: DialogThemeData(
      backgroundColor: Cores.lateral,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Cores.linha),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Cores.lateral,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: Cores.lateral,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    appBarTheme: const AppBarTheme(backgroundColor: Cores.fundo, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Cores.cartao,
      border: borda(Cores.linha),
      enabledBorder: borda(Cores.linha),
      focusedBorder: borda(Cores.destaque),
      labelStyle: const TextStyle(color: Cores.apagado),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Cores.destaque,
        foregroundColor: Cores.lateral,
        minimumSize: const Size(44, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        elevation: 0,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Cores.verde : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(Cores.lateral),
      side: const BorderSide(color: Cores.apagado, width: 2),
      shape: const CircleBorder(),
    ),
  );
}

// ---------- utilidades de data e dinheiro ----------
final _real = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
String reais(num v) => _real.format(v);

String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dataDe(String? s) {
  final p = (s ?? '').split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return DateTime.now();
  return DateTime(p[0]!, p[1]!, p[2]!);
}

String hoje() => iso(DateTime.now());
DateTime segunda(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));
String mesDe(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

const meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];
const diasCurtos = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const diasLongos = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'];

String maiuscula(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String nomeMes(DateTime d) => '${maiuscula(meses[d.month - 1])} ${d.year}';
String diaMes(String s) {
  final d = dataDe(s);
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

double numero(Object? v) {
  if (v is num) return v.toDouble();
  var s = (v ?? '').toString().replaceAll(RegExp(r'[^\d,.\-]'), '');
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    s = s.replaceAll('.', ''); // 3.200 = três mil e duzentos
  }
  return double.tryParse(s) ?? 0;
}

const categorias = [
  'Mercado',
  'Contas da casa',
  'Roupa',
  'Comida',
  'Diversão e saídas',
  'Equipamentos',
  'Assinaturas',
  'Cartão de crédito',
  'Outros',
];
