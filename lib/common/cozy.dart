/// Cosy, solid UI pieces: cream paper, chunky outlines and buttons that sit on a
/// darker "lip", in the spirit of island life games.
library;

import 'package:flutter/material.dart';

class Cozy {
  static const paper = Color(0xFFFAF2D9);
  static const card = Color(0xFFFFFDF2);
  static const line = Color(0xFFE8DDB5);
  static const ink = Color(0xFF66493B);
  static const muted = Color(0xFF9C8472);

  static const darkPaper = Color(0xFF1F1B15);
  static const darkCard = Color(0xFF2E2820);
  static const darkLine = Color(0xFF4C4233);
  static const darkInk = Color(0xFFF3E9D2);

  static const headingFont = 'Fredoka';
  static const bodyFont = 'Nunito';

  /// Pastel fill and matching ink for round icon bubbles.
  static const bubbles = [
    (Color(0xFFCBEBC6), Color(0xFF3F7D3B)),
    (Color(0xFFC3E0F4), Color(0xFF2F6E99)),
    (Color(0xFFF8CCC6), Color(0xFFB0524A)),
    (Color(0xFFFCE5A6), Color(0xFF96701A)),
  ];

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color surface(BuildContext context) =>
      _dark(context) ? darkCard : card;

  static Color outline(BuildContext context) =>
      _dark(context) ? darkLine : line;

  /// An opaque wash of [color] over the card colour.
  static Color tint(BuildContext context, Color color, double amount) =>
      Color.lerp(surface(context), color, amount)!;

  static Color darken(Color color, [double amount = 0.28]) =>
      Color.lerp(color, Colors.black, amount)!;

  static List<BoxShadow> lip(Color color, [double depth = 4]) => [
    BoxShadow(color: color, offset: Offset(0, depth)),
  ];

  /// A solid panel with an outline and a raised edge. [highlight] tints it.
  static BoxDecoration box(
    BuildContext context, {
    Color? highlight,
    double radius = 22,
    bool raised = true,
  }) {
    final edge = highlight == null
        ? outline(context)
        : tint(context, highlight, 0.55);
    return BoxDecoration(
      color: highlight == null
          ? surface(context)
          : tint(context, highlight, 0.14),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: edge, width: 2),
      boxShadow: raised ? lip(edge) : null,
    );
  }

  /// A filled, saturated block for headline numbers and primary actions.
  static BoxDecoration solid(Color color, {double radius = 24}) =>
      BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: darken(color, 0.15), width: 2),
        boxShadow: lip(darken(color), 5),
      );

  /// A round badge.
  static BoxDecoration dot(Color color) => BoxDecoration(
    shape: BoxShape.circle,
    color: color,
    border: Border.all(color: darken(color, 0.12), width: 2),
  );

  static ThemeData theme(Color accent, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final paperColor = dark ? darkPaper : paper;
    final cardColor = dark ? darkCard : card;
    final lineColor = dark ? darkLine : line;
    final inkColor = dark ? darkInk : ink;

    OutlineInputBorder field(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color, width: 2),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFont,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
      ).copyWith(surface: cardColor, onSurface: inkColor),
    );

    TextStyle? heading(TextStyle? s) =>
        s?.copyWith(fontFamily: headingFont, fontWeight: FontWeight.w600);
    final text = base.textTheme.apply(
      bodyColor: inkColor,
      displayColor: inkColor,
    );

    return base.copyWith(
      scaffoldBackgroundColor: paperColor,
      cardColor: cardColor,
      textTheme: text.copyWith(
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
        titleMedium: heading(text.titleMedium),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: paperColor,
        foregroundColor: inkColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: headingFont,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: inkColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 4,
        shadowColor: lineColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: lineColor, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          elevation: 6,
          shadowColor: darken(accent),
          side: BorderSide(color: darken(accent, 0.15), width: 2),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: headingFont,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        border: field(lineColor),
        enabledBorder: field(lineColor),
        focusedBorder: field(accent),
        errorBorder: field(const Color(0xFFD9675F)),
        focusedErrorBorder: field(const Color(0xFFD9675F)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: bubbles.first.$1,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? bubbles.first.$2
                : muted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: lineColor, width: 2),
        ),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: paperColor),
      dividerTheme: DividerThemeData(color: lineColor, thickness: 2),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: paperColor),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

/// A raised cream panel.
class CozyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const CozyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: Cozy.box(context, radius: 28),
    child: child,
  );
}

/// A round pastel icon, coloured by [index].
class CozyBubble extends StatelessWidget {
  final IconData icon;
  final int index;
  final double size;

  const CozyBubble(this.icon, this.index, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = Cozy.bubbles[index % Cozy.bubbles.length];
    return Container(
      width: size,
      height: size,
      decoration: Cozy.dot(fill),
      child: Icon(icon, color: ink, size: size * 0.55),
    );
  }
}

/// A chunky pill button that sinks onto its lip while pressed.
class CozyButton extends StatefulWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const CozyButton({
    super.key,
    required this.text,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  State<CozyButton> createState() => _CozyButtonState();
}

class _CozyButtonState extends State<CozyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: Cozy.darken(widget.color, 0.15), width: 2),
          boxShadow: Cozy.lip(Cozy.darken(widget.color), _down ? 2 : 6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              widget.text,
              style: const TextStyle(
                fontFamily: Cozy.headingFont,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Dotted cream paper for full-screen backgrounds.
class CozyPaper extends StatelessWidget {
  final Widget child;
  const CozyPaper({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: CustomPaint(painter: _Dots(Cozy.outline(context)), child: child),
  );
}

class _Dots extends CustomPainter {
  final Color color;
  const _Dots(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var row = 0, y = 14.0; y < size.height; row++, y += 34) {
      for (var x = row.isEven ? 12.0 : 29.0; x < size.width; x += 34) {
        canvas.drawCircle(Offset(x, y), 2.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}
