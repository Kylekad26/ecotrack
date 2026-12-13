// Bottom tabs. The chosen one is a solid badge inside a dotted ring.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cozy.dart';

class CozyTab {
  final String label;
  final IconData icon;
  const CozyTab(this.label, this.icon);
}

class CozyTabBar extends StatelessWidget {
  final List<CozyTab> tabs;
  final int selected;
  final Color color;
  final ValueChanged<int> onSelect;

  const CozyTabBar({
    super.key,
    required this.tabs,
    required this.selected,
    required this.color,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Cozy.surface(context),
      border: Border(top: BorderSide(color: Cozy.outline(context), width: 2)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            for (final (i, tab) in tabs.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  child: InkResponse(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DottedRing(
                          color: i == selected ? color : null,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: i == selected ? Cozy.dot(color) : null,
                            child: Icon(
                              tab.icon,
                              size: 22,
                              color: i == selected ? Colors.white : Cozy.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tab.label,
                          style: TextStyle(
                            fontFamily: Cozy.headingFont,
                            fontSize: 12,
                            color: i == selected ? color : Cozy.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A circle of dots around [child]; none when [color] is null.
class DottedRing extends StatelessWidget {
  final Color? color;
  final Widget child;
  const DottedRing({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: color == null ? null : _Ring(color!),
    child: Padding(padding: const EdgeInsets.all(6), child: child),
  );
}

class _Ring extends CustomPainter {
  final Color color;
  const _Ring(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1.5;
    const dots = 18;
    for (var i = 0; i < dots; i++) {
      final angle = i * 2 * math.pi / dots;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * radius,
        1.7,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.color != color;
}
