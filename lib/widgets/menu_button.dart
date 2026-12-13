// The button that opens the sidebar, for the app bar of each tab's first page.
import 'package:flutter/material.dart';

class MenuScope extends InheritedWidget {
  final VoidCallback open;
  const MenuScope({super.key, required this.open, required super.child});

  static MenuScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MenuScope>();

  @override
  bool updateShouldNotify(MenuScope old) => false;
}

class MenuButton extends StatelessWidget {
  const MenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final menu = MenuScope.of(context);
    if (menu == null) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.menu_rounded),
      tooltip: 'Menu',
      onPressed: menu.open,
    );
  }
}

/// For pages the sidebar can open: the menu button when they were opened from
/// it, otherwise null so that the app bar shows its usual back arrow.
Widget? menuLeading(BuildContext context) =>
    MenuScope.of(context) == null ? null : const MenuButton();
