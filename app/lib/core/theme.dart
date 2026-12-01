import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Identité Ménage KGD : bleu marine profond (couleur du site, #071A33), bleu saphir et vert émeraude du logo.
class Kgd {
  static const Color navy = Color(0xFF071A33);
  static const Color navy2 = Color(0xFF0D2B52);
  static const Color blue = Color(0xFF1747C9);
  static const Color sky = Color(0xFF4F83F0);
  static const Color green = Color(0xFF1E9E3A);
  static const Color mist = Color(0xFFF3F6FB);
  static const Color ink = Color(0xFF0F172A);
}

/// Couleur avec transparence, sans dépendre d'API récentes de Flutter.
Color tint(Color c, double opacity) => c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

Color hexColor(String hex) {
  final h = hex.replaceFirst('#', '');
  return Color(int.parse('FF$h', radix: 16));
}

/// Titres élégants (serif), en écho à l'univers « joaillerie » du site.
TextStyle serif(double size, {FontWeight weight = FontWeight.w700, Color? color, double? height}) =>
    GoogleFonts.playfairDisplay(fontSize: size, fontWeight: weight, color: color, height: height);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: Kgd.blue, brightness: brightness).copyWith(
    primary: dark ? const Color(0xFF8FB0FF) : Kgd.blue,
    onPrimary: dark ? Kgd.navy : Colors.white,
    secondary: Kgd.green,
    surface: dark ? const Color(0xFF0F2342) : Colors.white,
    outlineVariant: dark ? const Color(0xFF223B63) : const Color(0xFFE1E7F0),
  );
  final bg = dark ? const Color(0xFF081528) : Kgd.mist;
  final base = ThemeData(brightness: brightness, useMaterial3: true).textTheme;
  final text = GoogleFonts.interTextTheme(base).apply(
    bodyColor: dark ? const Color(0xFFE6ECF7) : Kgd.ink,
    displayColor: dark ? const Color(0xFFE6ECF7) : Kgd.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: serif(22, color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide(color: scheme.outlineVariant, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Kgd.blue,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: tint(scheme.primary, 0.14),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500),
      ),
    ),
    dividerColor: scheme.outlineVariant,
  );
}

/// Décoration de champ commune à tous les formulaires.
InputDecoration deco(BuildContext context, String label, {IconData? icon, String? hint, String? suffix}) {
  final cs = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixText: suffix,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    filled: true,
    fillColor: cs.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: cs.outlineVariant)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: cs.outlineVariant)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: cs.primary, width: 2)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
  );
}
