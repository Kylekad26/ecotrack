import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth/auth_page.dart';
import 'common/cozy.dart';
import 'common/theme.dart';
import 'menu/settings_page.dart';
import 'shell/shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  await Firebase.initializeApp(); // ← KEEP THIS

  await rememberTheme();
  await loadReminder();

  runApp(const EcoTrackApp());
}

// ─── Root App ─────────────────────────────────────────────────────────────────
class EcoTrackApp extends StatelessWidget {
  const EcoTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, _) => ValueListenableBuilder<Color>(
        valueListenable: colorNotifier,
        builder: (_, accent, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: Cozy.theme(accent, Brightness.light),
          darkTheme: Cozy.theme(accent, Brightness.dark),
          home: const AuthGate(),
        ),
      ),
    );
  }
}

// ─── Auth Gate ────────────────────────────────────────────────────────────────
// Returning users with saved quiz results go straight to Dashboard
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!snapshot.hasData) return const AuthPage();
        return FutureBuilder<List<int>>(
          future: _loadAnswers(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final answers = snap.data ?? [];
            if (answers.isNotEmpty) return DashboardScreen(answers: answers);
            return const HomeScreen();
          },
        );
      },
    );
  }

  Future<List<int>> _loadAnswers() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];

    final saved = prefs.getStringList('answers_$uid');
    if (saved == null || saved.isEmpty) return [];
    return saved.map((e) => int.tryParse(e) ?? 0).toList();
  }
}
