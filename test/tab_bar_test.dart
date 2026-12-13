import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carbon_app/common/navigation.dart';

void main() {
  testWidgets('tapping a tab reports it and marks the selected one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var chosen = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: CozyTabBar(
            tabs: const [
              CozyTab('Tips', Icons.lightbulb),
              CozyTab('Track', Icons.check),
            ],
            selected: 0,
            color: Colors.green,
            onSelect: (i) => chosen = i,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Track'));
    expect(chosen, 1);
    expect(
      tester.getSemantics(find.text('Tips')),
      matchesSemantics(
        label: 'Tips',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });
}
