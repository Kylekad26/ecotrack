import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Theme Controllers ────────────────────────────────────────────────────────
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

/// The themes on offer, all made for the cream and brown interface.
const appPalettes = [
  ('Leaf', Color(0xFF2F7D52)),
  ('Sea', Color(0xFF2F6E99)),
  ('Clay', Color(0xFFA9564D)),
];

final ValueNotifier<Color> colorNotifier = ValueNotifier(appPalettes.first.$2);

/// Restores the chosen theme and saves later changes.
Future<void> rememberTheme() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getInt('accent');
  for (final (_, color) in appPalettes) {
    if (color.toARGB32() == saved) colorNotifier.value = color;
  }
  if (prefs.getBool('dark') ?? false) themeNotifier.value = ThemeMode.dark;
  colorNotifier.addListener(
    () => prefs.setInt('accent', colorNotifier.value.toARGB32()),
  );
  themeNotifier.addListener(
    () => prefs.setBool('dark', themeNotifier.value == ThemeMode.dark),
  );
}

// ─── Design Tokens ────────────────────────────────────────────────────────────
class AppColors {
  // Original colors (kept for dark mode)
  static const green = Color(0xFF2D7A4F);
  static const greenSurface = Color(0xFFF0F7F3);
  static const darkBg = Color(0xFF0F1A14);
  static const darkSurface = Color(0xFF1A2B20);
  static const darkCard = Color(0xFF213028);

  // Friend's recommended palette
  static const primaryGreen = Color(0xFF2ECC71);
  static const darkGreen = Color(0xFF145A32);
  static const accent = Color(0xFF58D68D);
  static const background = Color(0xFFF4FFF6);
}
