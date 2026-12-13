import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/cozy.dart';
import 'screens/action_plan_page.dart';
import 'log_history.dart';
import 'activity.dart';
import 'profile_location.dart';
import 'prompts.dart';
import 'score.dart';
import 'sources.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
  static const greenLight = Color(0xFF4CAF72);
  static const greenSurface = Color(0xFFF0F7F3);
  static const cream = Color(0xFFFAF8F5);
  static const darkBg = Color(0xFF0F1A14);
  static const darkSurface = Color(0xFF1A2B20);
  static const darkCard = Color(0xFF213028);

  // Friend's recommended palette
  static const primaryGreen = Color(0xFF2ECC71);
  static const darkGreen = Color(0xFF145A32);
  static const accent = Color(0xFF58D68D);
  static const background = Color(0xFFF4FFF6);
}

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

// ─── Auth Page ────────────────────────────────────────────────────────────────
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut));
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _toggle() {
    _animCtrl.reset();
    setState(() {
      _isLogin = !_isLogin;
      _errorMessage = null;
    });
    _animCtrl.forward();
  }

  String _friendlyError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found for this email. Please sign up first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-email':
        return 'This email address doesn\'t look right. Please check it.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'operation-not-allowed':
        return 'Email sign-in is not enabled. Contact support.';
      case 'invalid-credential':
        return 'Email or password is incorrect. Please try again.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();
    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        activity.value = {};
        place.value = null;
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                SizedBox(width: 10),
                Text('Account created! Please log in.'),
              ],
            ),
            backgroundColor: AppColors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        setState(() => _isLogin = true);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = colorNotifier.value;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: Cozy.dot(Cozy.tint(context, accent, 0.12)),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: Cozy.dot(Cozy.tint(context, accent, 0.09)),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: size.width > 600 ? size.width * 0.2 : 28,
                  vertical: 24,
                ),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 88,
                              height: 88,
                              decoration: Cozy.dot(
                                Cozy.tint(context, accent, 0.18),
                              ),
                              child: Icon(
                                Icons.eco_rounded,
                                size: 44,
                                color: accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            _isLogin ? 'Welcome back' : 'Create account',
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isLogin
                                ? 'Track your eco journey'
                                : 'Start living sustainably',
                            style: TextStyle(
                              fontSize: 15,
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 40),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            child: _errorMessage != null
                                ? _ErrorBanner(
                                    message: _errorMessage!,
                                    onDismiss: () =>
                                        setState(() => _errorMessage = null),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(
                                Icons.mail_outline_rounded,
                                size: 20,
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Email is required';
                              }
                              if (!v.contains('@') || !v.contains('.')) {
                                return 'Enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: Cozy.muted,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) {
                                return 'Password is required';
                              }
                              if (!_isLogin && v.length < 6) {
                                return 'Use at least 6 characters';
                              }
                              return null;
                            },
                          ),
                          if (_isLogin) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _sendPasswordReset,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 28),
                          SizedBox(
                            height: 54,
                            child: ElevatedButton(
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isLogin ? 'Log In' : 'Create Account',
                                      style: const TextStyle(fontSize: 16),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _isLogin
                                    ? "Don't have an account? "
                                    : 'Already have an account? ',
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white54
                                      : Colors.black45,
                                  fontSize: 14,
                                ),
                              ),
                              GestureDetector(
                                onTap: _toggle,
                                child: Text(
                                  _isLogin ? 'Sign Up' : 'Log In',
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(
        () => _errorMessage = 'Enter your email above to reset your password.',
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Password reset email sent to $email'),
          backgroundColor: AppColors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = _friendlyError(e));
    }
  }
}

// ─── Error Banner ─────────────────────────────────────────────────────────────
class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;
  const _ErrorBanner({required this.message, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEF9A9A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFE53935),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFFC62828),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
          GestureDetector(
            onTap: onDismiss,
            child: const Icon(
              Icons.close_rounded,
              color: Color(0xFFE57373),
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Home Screen ──────────────────────────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final List<AnimationController> _leafControllers = [];

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < 18; i++) {
      final ctrl = AnimationController(
        vsync: this,
        duration: Duration(seconds: 6 + (i % 5)),
      )..repeat();
      _leafControllers.add(ctrl);
    }
    loadPlace();
  }

  @override
  void dispose() {
    for (final c in _leafControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid != null) {
                await prefs.remove('answers_$uid');
              }
              activity.value = {};
              place.value = null;
              await FirebaseAuth.instance.signOut();
            },
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: ValueListenableBuilder<Color>(
        valueListenable: colorNotifier,
        builder: (context, accent, _) => CozyPaper(
          child: Stack(
            children: [
              // Looping leaves
              ...List.generate(18, (index) {
                return AnimatedBuilder(
                  animation: _leafControllers[index],
                  builder: (_, _) {
                    final value = _leafControllers[index].value;
                    return Positioned(
                      top: (value * 900) % 900,
                      left: (index * 38.0) % 380,
                      child: Icon(
                        index % 2 == 0 ? Icons.eco : Icons.park,
                        color: Cozy.bubbles.first.$1,
                        size: 16 + (index % 3) * 5.0,
                      ),
                    );
                  },
                );
              }),
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: CozyCard(
                      padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Hero(
                            tag: 'eco-logo',
                            child: CozyBubble(Icons.eco_rounded, 0, size: 112),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'EcoTrack',
                            style: Theme.of(
                              context,
                            ).textTheme.headlineMedium?.copyWith(fontSize: 42),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Sustainable Living Made Easy',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Cozy.muted, fontSize: 16),
                          ),
                          if (user?.email != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              decoration: Cozy.box(context, raised: false),
                              child: Text(
                                user!.email!,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                          const SizedBox(height: 32),
                          CozyButton(
                            text: 'Start analysis',
                            icon: Icons.play_arrow_rounded,
                            color: accent,
                            onTap: () async {
                              if (place.value == null) await askPlace(context);
                              if (!context.mounted) return;
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const QuizScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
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
}

// ─── Quiz ─────────────────────────────────────────────────────────────────────
class Question {
  final String text;
  final List<String> options;
  final List<int> points;
  const Question({
    required this.text,
    required this.options,
    required this.points,
  });
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen>
    with SingleTickerProviderStateMixin {
  int idx = 0;
  final List<int> ans = [];

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  static const questions = [
    Question(
      text: 'How do you usually travel for your daily activities?',
      options: [
        '🚶 Walk or bicycle',
        '🚌 Public transport',
        '🛵 Two-wheeler',
        '🚗 Car (alone)',
      ],
      points: [5, 20, 40, 70],
    ),
    Question(
      text: 'How far do you travel on a normal day?',
      options: [
        '📍 Less than 2 km',
        '📍 2–5 km',
        '📍 5–15 km',
        '📍 More than 15 km',
      ],
      points: [5, 15, 35, 60],
    ),
    Question(
      text: 'How often do you use air conditioning or heating?',
      options: [
        '🌿 Rarely/never',
        '🌡️ 1–2 hours',
        '🌡️ 3–6 hours',
        '❄️ More than 6 hours',
      ],
      points: [10, 30, 55, 80],
    ),
    Question(
      text: 'How much electricity does your household use daily?',
      options: [
        '💡 Very low (lights/fans)',
        '⚡ Moderate',
        '🔌 High (many appliances)',
        '🏭 Very high (AC/electronics)',
      ],
      points: [10, 30, 55, 80],
    ),
    Question(
      text: 'What type of food do you mostly eat?',
      options: [
        '🌱 Mostly plant-based',
        '🥛 Vegetarian with dairy',
        '🍳 Mixed diet',
        '🍗 Meat heavy diet',
      ],
      points: [10, 25, 50, 75],
    ),
    Question(
      text: 'How often do you order food delivery or takeaway?',
      options: [
        '✅ Rarely',
        '📦 1–2 times/week',
        '📦 3–5 times/week',
        '📦 Almost daily',
      ],
      points: [10, 25, 50, 70],
    ),
    Question(
      text: 'How much waste do you generate daily?',
      options: [
        '♻️ Very little (reuse/recycle)',
        '🗑️ Normal household',
        '🗑️ Quite a lot',
        '🗑️ Very high waste',
      ],
      points: [10, 30, 55, 75],
    ),
    Question(
      text: 'How often do you recycle or separate waste?',
      options: ['✅ Always', '🔄 Often', '🔄 Sometimes', '❌ Rarely/never'],
      points: [5, 20, 40, 70],
    ),
    Question(
      text: 'How long are your daily showers?',
      options: [
        '🚿 Less than 5 min',
        '🚿 5–10 min',
        '🚿 10–20 min',
        '🚿 More than 20 min',
      ],
      points: [5, 20, 40, 65],
    ),
    Question(
      text: 'How often do you switch off lights/appliances when not in use?',
      options: ['✅ Always', '💡 Often', '💡 Sometimes', '❌ Rarely'],
      points: [5, 20, 40, 70],
    ),
    Question(
      text: 'How many electronic devices do you actively use daily?',
      options: [
        '📱 1 device',
        '💻 2 devices',
        '🖥️ 3–4 devices',
        '📺 5 or more',
      ],
      points: [10, 25, 45, 70],
    ),
    Question(
      text: 'How often do you buy new clothes or products?',
      options: [
        '✅ Rarely (when needed)',
        '🛍️ Occasionally',
        '🛍️ Frequently',
        '🛍️ Very frequently',
      ],
      points: [10, 25, 50, 75],
    ),
    Question(
      text: 'How often do you use reusable bags or bottles?',
      options: ['✅ Always', '👜 Often', '👜 Sometimes', '❌ Rarely'],
      points: [5, 20, 40, 70],
    ),
    Question(
      text: 'How much packaged or processed food do you consume?',
      options: ['🌿 Very little', '📦 Moderate', '📦 High', '📦 Very high'],
      points: [10, 30, 55, 75],
    ),
    Question(
      text:
          'How often do you use eco-friendly habits (saving water, reducing plastic)?',
      options: ['✅ Always', '🌿 Often', '🌿 Sometimes', '❌ Rarely'],
      points: [5, 20, 40, 70],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _onAnswer(int i) async {
    await _animCtrl.reverse();
    setState(() {
      ans.add(i);
      if (idx < questions.length - 1) {
        idx++;
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => ResultScreen(answers: ans)),
        );
        return;
      }
    });
    _animCtrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final q = questions[idx];
    final progress = (idx + 1) / questions.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eco Assessment'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${idx + 1} / ${questions.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            height: 6,
            decoration: BoxDecoration(
              color: Cozy.tint(context, accent, 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progress,
              child: Container(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: Cozy.box(
                        context,
                        highlight: accent,
                        radius: 20,
                        raised: false,
                      ),
                      child: Text(
                        'Question ${idx + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.text,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SourceNote(questionSources[idx]),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.separated(
                        itemCount: q.options.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => _OptionTile(
                          label: q.options[i],
                          number: i + 1,
                          accent: accent,
                          onTap: () => _onAnswer(i),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final int number;
  final Color accent;
  final VoidCallback onTap;
  const _OptionTile({
    required this.label,
    required this.number,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.elasticOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: Cozy.box(context, radius: 24),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: Cozy.dot(
                    Cozy.bubbles[(number - 1) % Cozy.bubbles.length].$1,
                  ),
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 15)),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 14, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Score Helpers ────────────────────────────────────────────────────────────
int computeTotalPoints(List<int> answerIndices) {
  int total = 0;
  for (int i = 0; i < answerIndices.length; i++) {
    final q = _QuizScreenState.questions[i];
    total += q.points[answerIndices[i]];
  }
  return total;
}

/// The most points the quiz can give: the sum of each question's highest.
const maxQuizPoints = 1075;

/// The fewest points the quiz can give: every greenest answer.
final int minQuizPoints = _QuizScreenState.questions.fold(
  0,
  (total, q) => total + q.points.reduce((a, b) => a < b ? a : b),
);

/// The quiz score, 0 (all greenest) to 100 (all worst). See score.dart.
int computePercentage(List<int> answerIndices) =>
    percentageForPoints(computeTotalPoints(answerIndices));

int percentageForPoints(int total) =>
    quizScore(total, min: minQuizPoints, max: maxQuizPoints);

/// The score shown everywhere: the quiz plus the last week's actions.
int liveScore(List<int> answers) =>
    scoreOn(computePercentage(answers), activity.value, DateTime.now());

String buildQuizSummary(List<int> answers) {
  if (answers.isEmpty) return 'No quiz data available.';
  final questions = _QuizScreenState.questions;
  final buffer = StringBuffer();
  final pct = computePercentage(answers);
  final totalPts = computeTotalPoints(answers);
  buffer.writeln('QUIZ RESULTS SUMMARY:');
  buffer.writeln(
    'Total carbon score: $totalPts / $maxQuizPoints points ($pct%) — lower is more eco-friendly.',
  );
  buffer.writeln('');
  buffer.writeln('Detailed answers:');
  for (int i = 0; i < answers.length && i < questions.length; i++) {
    final q = questions[i];
    final chosenOption = q.options[answers[i]]
        .replaceAll(RegExp(r'[^\x00-\x7F]'), '')
        .trim();
    final pts = q.points[answers[i]];
    buffer.writeln('Q${i + 1}. ${q.text}');
    buffer.writeln('   Answer: $chosenOption ($pts pts)');
  }
  return buffer.toString();
}

// ─── Result Screen ────────────────────────────────────────────────────────────
class ResultScreen extends StatefulWidget {
  final List<int> answers;
  const ResultScreen({super.key, required this.answers});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saving = false;

  Map<String, dynamic> get _result {
    final pct = computePercentage(widget.answers);
    if (pct <= 25) {
      return {
        'rank': 'Earth Warrior 🌍',
        'desc': 'Elite status! True protector of the planet.',
        'score': pct,
      };
    }
    if (pct <= 50) {
      return {
        'rank': 'Banyan Guardian 🌳',
        'desc': 'Amazing! You are a sustainability leader.',
        'score': pct,
      };
    }
    if (pct <= 75) {
      return {
        'rank': 'Green Sapling 🌿',
        'desc': 'Good progress! You\'re making a real difference.',
        'score': pct,
      };
    }
    return {
      'rank': 'Eco-Seedling 🌱',
      'desc': 'You\'re just starting! Let\'s work on basic habits.',
      'score': pct,
    };
  }

  Future<void> _saveAndContinue(BuildContext context) async {
    setState(() => _saving = true);

    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final email = FirebaseAuth.instance.currentUser?.email ?? '';

    // Save locally with SharedPreferences (per user)
    await prefs.setStringList(
      'answers_$uid',
      widget.answers.map((e) => e.toString()).toList(),
    );

    await loadActivity();
    await loadPlace();

    // Upload to Firebase Leaderboard
    await publishToLeaderboard(
      uid: uid,
      email: email,
      carbonScore: liveScore(widget.answers),
      region: place.value?.country ?? 'Unknown',
    );

    if (!context.mounted) return;

    setState(() => _saving = false);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardScreen(answers: widget.answers),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _result;
    final accent = colorNotifier.value;
    final pct = data['score'] as int;
    final totalPoints = computeTotalPoints(widget.answers);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'YOUR CARBON SCORE',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$totalPoints quiz points, where $minQuizPoints is greenest',
                  style: const TextStyle(color: Cozy.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: pct.toDouble()),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOut,
                  builder: (_, val, _) => Text(
                    '${val.toInt()}%',
                    style: TextStyle(
                      fontSize: 88,
                      fontWeight: FontWeight.w900,
                      color: accent,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Lower % = More Eco-Friendly',
                  style: TextStyle(color: Cozy.muted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                  decoration: Cozy.box(
                    context,
                    highlight: accent,
                    radius: 30,
                    raised: false,
                  ),
                  child: Text(
                    data['rank'],
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  data['desc'],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Cozy.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 50),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _saving ? null : () => _saveAndContinue(context),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'GO TO DASHBOARD',
                            style: TextStyle(fontSize: 15),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Carbon Service ───────────────────────────────────────────────────────────
class CarbonService {
  static int calculateScore(List<int> answerIndices) =>
      computePercentage(answerIndices);

  static String getLevel(int pct) {
    if (pct <= 25) return 'Earth Warrior 🌍';
    if (pct <= 50) return 'Banyan Guardian 🌳';
    if (pct <= 75) return 'Green Sapling 🌿';
    return 'Eco Seedling 🌱';
  }

  static int getAvatarLevel(int pct) {
    if (pct <= 25) return 4;
    if (pct <= 50) return 3;
    if (pct <= 75) return 2;
    return 1;
  }

  static String getAvatarTitle(int level) {
    switch (level) {
      case 4:
        return 'Earth Warrior 🌍';
      case 3:
        return 'Banyan Guardian 🌳';
      case 2:
        return 'Green Sapling 🌿';
      default:
        return 'Eco Seedling 🌱';
    }
  }

  static IconData getAvatarIcon(int level) {
    switch (level) {
      case 4:
        return Icons.public_rounded;
      case 3:
        return Icons.park_rounded;
      case 2:
        return Icons.eco_rounded;
      default:
        return Icons.grass_rounded;
    }
  }
}

// ─── Dashboard ────────────────────────────────────────────────────────────────
class DashboardScreen extends StatefulWidget {
  final List<int> answers;
  const DashboardScreen({super.key, required this.answers});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _tabIdx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await loadActivity();
      await loadPlace();
      if (place.value == null && mounted) await askPlace(context);
    });
  }

  /// The score for each recent day since the first logged action.
  Map<String, int> _recentScores() {
    if (activity.value.isEmpty) return {};
    final first = (activity.value.keys.toList()..sort()).first;
    final quiz = computePercentage(widget.answers);
    final today = DateTime.now();
    return {
      for (var i = 0; i < 7; i++)
        if (dayKey(
              DateTime(today.year, today.month, today.day - i),
            ).compareTo(first) >=
            0)
          dayKey(DateTime(today.year, today.month, today.day - i)): scoreOn(
            quiz,
            activity.value,
            DateTime(today.year, today.month, today.day - i),
          ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      SuggestionsPage(answers: widget.answers),
      ChatbotPage(answers: widget.answers),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Eco Dashboard')),
      drawer: _buildDrawer(context),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey(_tabIdx),
          child: ListenableBuilder(
            listenable: Listenable.merge([activity, place]),
            builder: (_, _) => pages[_tabIdx],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIdx,
        onDestinationSelected: (i) => setState(() => _tabIdx = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Tips',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'AI Chat',
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: SingleChildScrollView(
        child: Column(
          children: [
            ValueListenableBuilder<Color>(
              valueListenable: colorNotifier,
              builder: (_, accent, _) => UserAccountsDrawerHeader(
                decoration: BoxDecoration(color: accent),
                accountName: const Text(
                  'Eco Explorer',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                accountEmail: Text(
                  FirebaseAuth.instance.currentUser?.email ??
                      'Champion of the Earth 🌍',
                ),
                currentAccountPicture: const CircleAvatar(
                  backgroundImage: AssetImage('assets/images/profile.png'),
                ),
              ),
            ),

            // HOME
            ListTile(
              leading: const CozyBubble(Icons.home_outlined, 0, size: 38),
              title: const Text('Home'),
              onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
            ),

            const Divider(height: 1),

            // RETAKE QUIZ
            ListTile(
              leading: const CozyBubble(Icons.refresh_rounded, 1, size: 38),
              title: const Text('Retake Quiz'),
              subtitle: const Text(
                'Update your carbon score',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid != null) {
                  await prefs.remove('answers_$uid');
                }
                if (!context.mounted) return;
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QuizScreen()),
                );
              },
            ),

            const Divider(height: 1),

            // MAIN FEATURES
            ListTile(
              leading: const CozyBubble(Icons.bar_chart_rounded, 2, size: 38),
              title: const Text('Carbon Dashboard'),
              subtitle: const Text(
                'Weekly progress chart',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                final navigator = Navigator.of(context);
                navigator.pop();
                final today = DateTime.now();
                navigator.push(
                  MaterialPageRoute(
                    builder: (_) => CarbonDashboardPage(
                      weeklyScores: weekScores(
                        _recentScores(),
                        liveScore(widget.answers).toDouble(),
                        today,
                      ),
                      days: weekLabels(today),
                      answers: widget.answers,
                    ),
                  ),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(Icons.checklist_rounded, 3, size: 38),
              title: const Text('My Action Plan'),
              subtitle: const Text(
                'Your biggest wins',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ActionPlanPage(
                      questions: _QuizScreenState.questions,
                      answers: widget.answers,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const CozyBubble(
                Icons.emoji_nature_rounded,
                4,
                size: 38,
              ),
              title: const Text('My Eco Avatar'),
              subtitle: const Text(
                'See your eco level & rank',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AvatarPage(
                      score: widget.answers.isEmpty
                          ? 0
                          : liveScore(widget.answers),
                    ),
                  ),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(
                Icons.person_outline_rounded,
                5,
                size: 38,
              ),
              title: const Text('My Profile'),
              subtitle: const Text(
                'Points, streak & stats',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute(
                    builder: (_) => ProfilePage(
                      ecoPoints: ecoPointsFor(activity.value),
                      streak: currentStreak(
                        activity.value.keys.toSet(),
                        DateTime.now(),
                      ),
                      score: widget.answers.isEmpty
                          ? 0
                          : liveScore(widget.answers),
                    ),
                  ),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(Icons.leaderboard_rounded, 6, size: 38),
              title: const Text('Leaderboard'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardPage()),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(
                Icons.edit_calendar_rounded,
                7,
                size: 38,
              ),
              title: const Text('Daily Eco Log'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ScoreUpdaterPage(answers: widget.answers),
                  ),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(Icons.checklist_rounded, 8, size: 38),
              title: const Text('Weekly Habits'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HabitTrackerPage()),
                );
              },
            ),

            const Divider(height: 1),

            // SETTINGS
            ListTile(
              leading: const CozyBubble(Icons.settings_outlined, 9, size: 38),
              title: const Text('Settings & Themes'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(
                Icons.info_outline_rounded,
                10,
                size: 38,
              ),
              title: const Text('About EcoTrack'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutPage()),
                );
              },
            ),

            ListTile(
              leading: const CozyBubble(Icons.menu_book_rounded, 11, size: 38),
              title: const Text('Sources & scoring'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SourcesPage()),
                );
              },
            ),

            const SizedBox(height: 20),

            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'v1.3.0',
                style: TextStyle(color: Cozy.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Carbon Dashboard Page ────────────────────────────────────────────────────
class CarbonDashboardPage extends StatelessWidget {
  final List<double?> weeklyScores;
  final List<String> days;
  final List<int> answers;
  const CarbonDashboardPage({
    super.key,
    required this.weeklyScores,
    required this.days,
    required this.answers,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = weeklyScores.last!.toInt();
    final known = weeklyScores.nonNulls.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Carbon Dashboard')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: Cozy.solid(accent),
            child: Row(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: current / 100),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOut,
                  builder: (_, val, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 80,
                        height: 80,
                        child: CircularProgressIndicator(
                          value: val,
                          strokeWidth: 7,
                          backgroundColor: Cozy.darken(accent),
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '${(val * 100).toInt()}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Today\'s Carbon Score',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CarbonService.getLevel(current),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Weekly avg: ${(known.reduce((a, b) => a + b) / known.length).toInt()}%',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                      const Text(
                        'Lower % = better 🌿',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Weekly Progress',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Carbon score over 7 days (lower = more eco-friendly)',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white54 : Colors.black45,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 240,
            padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
            decoration: Cozy.box(context),
            child: BarChart(
              BarChartData(
                maxY: 100,
                minY: 0,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: Cozy.outline(context), strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: 25,
                      getTitlesWidget: (val, _) => Text(
                        '${val.toInt()}',
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark ? Colors.white38 : Colors.black38,
                        ),
                      ),
                    ),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        final i = val.toInt();
                        if (i < 0 || i >= days.length) return const SizedBox();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            days[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == 6
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: i == 6
                                  ? accent
                                  : (isDark ? Colors.white54 : Colors.black45),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(weeklyScores.length, (i) {
                  final isToday = i == weeklyScores.length - 1;
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: weeklyScores[i] ?? 0,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                        color: isToday
                            ? accent
                            : Cozy.tint(context, accent, 0.60),
                      ),
                    ],
                  );
                }),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => accent,
                    getTooltipItem: (group, _, rod, _) =>
                        weeklyScores[group.x] == null
                        ? null
                        : BarTooltipItem(
                            '${rod.toY.toInt()}%\n${rod.toY <= 40
                                ? "🌿 Great"
                                : rod.toY <= 65
                                ? "⚠️ Okay"
                                : "🔴 High"}',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Category Breakdown',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _CategoryRow(
            label: 'Transport',
            pointsEarned: answers.isNotEmpty
                ? _QuizScreenState.questions[0].points[answers[0]]
                : 20,
            maxPoints: 70,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Energy Use',
            pointsEarned: answers.length > 2
                ? _QuizScreenState.questions[2].points[answers[2]]
                : 30,
            maxPoints: 80,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Waste',
            pointsEarned: answers.length > 6
                ? _QuizScreenState.questions[6].points[answers[6]]
                : 30,
            maxPoints: 75,
            accent: accent,
          ),
          _CategoryRow(
            label: 'Diet',
            pointsEarned: answers.length > 4
                ? _QuizScreenState.questions[4].points[answers[4]]
                : 25,
            maxPoints: 75,
            accent: accent,
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final String label;
  final int pointsEarned;
  final int maxPoints;
  final Color accent;
  const _CategoryRow({
    required this.label,
    required this.pointsEarned,
    required this.maxPoints,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final pct = pointsEarned / maxPoints;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Text(
                '$pointsEarned / $maxPoints pts',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, val, _) => LinearProgressIndicator(
                value: val,
                minHeight: 8,
                backgroundColor: Cozy.tint(context, accent, 0.20),
                valueColor: AlwaysStoppedAnimation(accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Avatar Page ──────────────────────────────────────────────────────────────
class AvatarPage extends StatelessWidget {
  final int score;
  const AvatarPage({super.key, required this.score});

  // ── picks the right asset image, falls back to icon if missing ──────────
  Widget _buildAvatarImage(int level, Color accent, IconData icon) {
    final imagePath = level == 4
        ? 'assets/images/avatar3.png'
        : level == 3
        ? 'assets/images/avatar2.png'
        : level >= 2
        ? 'assets/images/avatar1.png'
        : null;

    if (imagePath != null) {
      return ClipOval(
        child: Image.asset(
          imagePath,
          width: 90,
          height: 90,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Icon(icon, size: 70, color: accent),
        ),
      );
    }
    return Icon(icon, size: 70, color: accent);
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final level = CarbonService.getAvatarLevel(score);
    final title = CarbonService.getAvatarTitle(level);
    final icon = CarbonService.getAvatarIcon(level);
    final levels = [
      {
        'level': 1,
        'title': 'Eco Seedling 🌱',
        'icon': Icons.grass_rounded,
        'range': '>75%',
      },
      {
        'level': 2,
        'title': 'Green Sapling 🌿',
        'icon': Icons.eco_rounded,
        'range': '51–75%',
      },
      {
        'level': 3,
        'title': 'Banyan Guardian 🌳',
        'icon': Icons.park_rounded,
        'range': '26–50%',
      },
      {
        'level': 4,
        'title': 'Earth Warrior 🌍',
        'icon': Icons.public_rounded,
        'range': '≤25%',
      },
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('My Eco Avatar')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.5, end: 1.0),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.elasticOut,
                  builder: (_, scale, _) => Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Cozy.surface(context),
                        border: Border.all(color: accent, width: 5),
                        boxShadow: Cozy.lip(Cozy.darken(accent), 6),
                      ),
                      // ── avatar image with icon fallback ───────────────
                      child: _buildAvatarImage(level, accent, icon),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Level $level / 4',
                  style: const TextStyle(color: Cozy.muted, fontSize: 14),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: Cozy.box(
                    context,
                    highlight: accent,
                    radius: 18,
                    raised: false,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Carbon Score',
                            style: TextStyle(fontSize: 13),
                          ),
                          Text(
                            '$score%',
                            style: TextStyle(
                              fontSize: 13,
                              color: accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Lower score = more eco-friendly',
                        style: TextStyle(fontSize: 11, color: Cozy.muted),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: score / 100),
                          duration: const Duration(milliseconds: 1000),
                          curve: Curves.easeOut,
                          builder: (_, val, _) => LinearProgressIndicator(
                            value: val,
                            minHeight: 10,
                            backgroundColor: Cozy.tint(context, accent, 0.20),
                            valueColor: AlwaysStoppedAnimation(accent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'All Levels',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...levels.map((l) {
            final lv = l['level'] as int;
            final isUnlocked = lv <= level;
            final isCurrent = lv == level;

            // ── level icon: use avatar image if unlocked ───────────────
            final levelIcon = l['icon'] as IconData;
            final levelImagePath = lv == 4
                ? 'assets/images/avatar3.png'
                : lv == 3
                ? 'assets/images/avatar2.png'
                : lv == 2
                ? 'assets/images/avatar1.png'
                : null;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: Cozy.box(
                context,
                highlight: isCurrent ? accent : null,
                radius: 20,
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: Cozy.dot(
                      Cozy.tint(
                        context,
                        isUnlocked ? accent : Cozy.muted,
                        0.18,
                      ),
                    ),
                    // ── use image in level list if available ───────────
                    child: levelImagePath != null && isUnlocked
                        ? ClipOval(
                            child: Image.asset(
                              levelImagePath,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  Icon(levelIcon, size: 26, color: accent),
                            ),
                          )
                        : Icon(
                            levelIcon,
                            size: 26,
                            color: isUnlocked ? accent : Cozy.muted,
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l['title'] as String,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: isUnlocked ? null : Cozy.muted,
                          ),
                        ),
                        Text(
                          '${l['range']} carbon score',
                          style: const TextStyle(
                            color: Cozy.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isCurrent)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Cozy.tint(context, accent, 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'CURRENT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accent,
                          letterSpacing: 0.8,
                        ),
                      ),
                    )
                  else if (!isUnlocked)
                    Icon(
                      Icons.lock_outline_rounded,
                      color: Cozy.muted,
                      size: 20,
                    ),
                  if (isUnlocked && !isCurrent)
                    Icon(Icons.check_circle_rounded, color: accent, size: 20),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ─── Profile Page ─────────────────────────────────────────────────────────────
class ProfilePage extends StatelessWidget {
  final int ecoPoints;
  final int streak;
  final int score;
  const ProfilePage({
    super.key,
    required this.ecoPoints,
    required this.streak,
    required this.score,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final user = FirebaseAuth.instance.currentUser;
    final level = CarbonService.getAvatarLevel(score);
    final title = CarbonService.getAvatarTitle(level);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 3),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/profile.png',
                      fit: BoxFit.cover,
                      width: 90,
                      height: 90,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user?.email?.split('@')[0] ?? 'Eco Explorer',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                if (user?.email != null)
                  Text(
                    user!.email!,
                    style: const TextStyle(color: Cozy.muted, fontSize: 13),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: Cozy.box(
                    context,
                    highlight: accent,
                    radius: 20,
                    raised: false,
                  ),
                  child: Text(
                    title,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: '$ecoPoints',
                  label: 'Eco Points',
                  icon: Icons.stars_rounded,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  value: '$streak days',
                  label: 'Current Streak',
                  icon: Icons.local_fire_department_rounded,
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  value: '$score%',
                  label: 'Carbon Score',
                  icon: Icons.eco_rounded,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  value: 'Lv $level',
                  label: 'Avatar Level',
                  icon: Icons.emoji_nature_rounded,
                  accent: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'Achievements',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _AchievementTile(
            icon: Icons.quiz_rounded,
            title: 'First Assessment',
            desc: 'Completed your first eco quiz',
            unlocked: true,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.local_fire_department_rounded,
            title: '5-Day Streak',
            desc: 'Logged or ticked actions 5 days in a row',
            unlocked: streak >= 5,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.eco_rounded,
            title: 'Green Sapling',
            desc: 'Score below 75% carbon',
            unlocked: score <= 75,
            accent: accent,
            isDark: isDark,
          ),
          _AchievementTile(
            icon: Icons.public_rounded,
            title: 'Earth Warrior',
            desc: 'Score below 25% — elite!',
            unlocked: level == 4,
            accent: accent,
            isDark: isDark,
          ),
          const SizedBox(height: 28),
          const Text(
            'Account',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.email_outlined, color: accent),
                  title: const Text('Email'),
                  subtitle: Text(user?.email ?? 'Not signed in'),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Log Out',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () async {
                    final prefs = await SharedPreferences.getInstance();
                    final uid = FirebaseAuth.instance.currentUser?.uid;
                    if (uid != null) {
                      await prefs.remove('answers_$uid');
                    }

                    activity.value = {};
                    place.value = null;
                    await FirebaseAuth.instance.signOut();

                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color accent;
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Cozy.box(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Cozy.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final bool unlocked;
  final Color accent;
  final bool isDark;
  const _AchievementTile({
    required this.icon,
    required this.title,
    required this.desc,
    required this.unlocked,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: Cozy.box(
        context,
        highlight: unlocked ? accent : null,
        radius: 20,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: Cozy.dot(
              Cozy.tint(context, unlocked ? accent : Cozy.muted, 0.2),
            ),
            child: Icon(icon, size: 22, color: unlocked ? accent : Cozy.muted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: unlocked ? null : Cozy.muted,
                  ),
                ),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12,
                    color: unlocked ? Cozy.muted : Cozy.muted,
                  ),
                ),
              ],
            ),
          ),
          if (unlocked)
            Icon(Icons.check_circle_rounded, color: accent, size: 20)
          else
            Icon(Icons.lock_outline_rounded, color: Cozy.muted, size: 18),
        ],
      ),
    );
  }
}

// ─── Suggestions Page ─────────────────────────────────────────────────────────
class SuggestionsPage extends StatefulWidget {
  final List<int> answers;
  const SuggestionsPage({super.key, required this.answers});

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  double treeScale = 0.6;
  bool showTips = false;

  double get progress {
    if (widget.answers.isEmpty) return 0;
    final pct = liveScore(widget.answers);
    return (1 - pct / 100).clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => treeScale = 1.0);
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => showTips = true);
    });
  }

  void _showGuide(String title, String subtitle, List<String> steps) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _GuideSheet(title: title, subtitle: subtitle, steps: steps),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // ── Forest Growth Card — now uses GlassCard ────────────────────────
        CozyCard(
          child: Column(
            children: [
              AnimatedScale(
                scale: treeScale,
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                child: Image.asset(
                  'assets/images/earth.png',
                  height: 56,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.park_rounded, size: 56, color: accent),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Forest Growth: ${(progress * 100).toInt()}%',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your eco-friendliness meter',
                style: TextStyle(fontSize: 12, color: Cozy.muted),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: Cozy.outline(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'Personalised Action Plans',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tap a card to see how to start',
          style: TextStyle(color: Cozy.muted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        AnimatedOpacity(
          opacity: showTips ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 800),
          child: Column(
            children: [
              if (place.value?.inIndia ?? false)
                _actionCard(
                  'PM Surya Ghar rooftop solar',
                  'Central subsidy for home solar panels.',
                  Icons.solar_power_rounded,
                  () => _showGuide(
                    'Switch to Rooftop Solar',
                    'PM Surya Ghar: Muft Bijli Yojana',
                    [
                      'Check your last 6 months\' electricity bills.',
                      'Apply on pmsuryaghar.gov.in, the national portal.',
                      'Choose a registered vendor in your city.',
                      'Confirm the current subsidy on the portal first.',
                    ],
                  ),
                )
              else
                _actionCard(
                  'Home energy check',
                  'Find what uses the most power.',
                  Icons.solar_power_rounded,
                  () => _showGuide(
                    'Cut Home Energy',
                    'Start with the big users',
                    [
                      'Compare your last few electricity bills.',
                      'Set cooling a degree or two higher, or heating lower.',
                      'Switch off devices at the plug when not in use.',
                      'Ask your supplier about renewable or solar options.',
                    ],
                  ),
                ),
              _actionCard(
                'Waste Segregation Pro',
                'Keep wet and dry waste apart.',
                Icons.delete_sweep_rounded,
                () => _showGuide(
                  'Sort Waste at Home',
                  'Check your city\'s bin colours and rules',
                  [
                    'Keep wet (food) and dry (recyclable) waste apart.',
                    'Wash plastic milk packets before recycling.',
                    'Start a balcony compost unit for fruit peels.',
                    'Hand over E-waste only to authorised collectors.',
                  ],
                ),
              ),
              _actionCard(
                'Cleaner commute',
                'Walk, cycle, share or ride transit.',
                Icons.electric_rickshaw_rounded,
                () => _showGuide('Greener Travel', 'One swap at a time', [
                  'Walk or cycle for trips under 2 km.',
                  'Try public transport for one regular journey.',
                  'Share rides with colleagues or neighbours.',
                  'If buying a vehicle, compare electric options.',
                ]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionCard(
    String title,
    String sub,
    IconData icon,
    VoidCallback onTap,
  ) {
    final accent = colorNotifier.value;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: Cozy.box(context, radius: 24),
        child: Row(
          children: [
            CozyBubble(
              icon,
              icon == Icons.solar_power_rounded
                  ? 3
                  : (title.startsWith('Waste') ? 1 : 0),
              size: 50,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 13, color: Cozy.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: accent),
          ],
        ),
      ),
    );
  }
}

class _GuideSheet extends StatelessWidget {
  final String title, subtitle;
  final List<String> steps;
  const _GuideSheet({
    required this.title,
    required this.subtitle,
    required this.steps,
  });

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Cozy.muted,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: Cozy.muted, fontSize: 14),
          ),
          const Divider(height: 36),
          const Text(
            'STEP-BY-STEP PLAN',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontSize: 11,
              color: Cozy.muted,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: steps.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── gradient step number circle ────────────────────────
                  Container(
                    width: 28,
                    height: 28,
                    decoration: Cozy.dot(accent),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: const TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // ── glow button replaces plain ElevatedButton ──────────────────
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: double.infinity,
              height: 54,
              decoration: Cozy.solid(accent, radius: 18),
              child: const Center(
                child: Text(
                  "I'LL START THIS TODAY!",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Chatbot Page ─────────────────────────────────────────────────────────────
// class ChatbotPage extends StatefulWidget {
//   final List<int> answers;
//   const ChatbotPage({super.key, required this.answers});

//   @override
//   State<ChatbotPage> createState() => _ChatbotPageState();
// }

class ChatbotPage extends StatefulWidget {
  final List<int> answers;
  const ChatbotPage({super.key, required this.answers});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<Map<String, dynamic>> _msgs = [];

  bool _isTyping = false;

  static const _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  // FAILSAFE MODEL ORDER
  static const List<String> _models = [
    "gemini-2.5-flash",
    "gemini-flash-latest",
    "gemini-2.0-flash",
    "gemini-2.5-flash-lite",
    "gemini-pro-latest",
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _addBotMessage(_buildGreeting());
    });
  }

  String _buildGreeting() {
    final pct = widget.answers.isEmpty ? null : liveScore(widget.answers);
    final rank = pct == null ? null : CarbonService.getLevel(pct);

    final sb = StringBuffer();
    sb.write('Hi! I\'m your Eco Assistant 🌱\n\n');

    if (pct != null) {
      sb.write('Your carbon score is **$pct%** — rank: **$rank**.\n\n');
    }

    sb.write(
      place.value == null
          ? 'Which country and city do you live in?'
          : 'Ask me how to cut it in ${place.value}.',
    );
    return sb.toString();
  }

  void _addBotMessage(String text) {
    setState(() => _msgs.add({'text': text, 'user': false}));
    _scrollToBottom();
  }

  Future<String?> _callGemini(
    String instructions,
    List<Map<String, dynamic>> contents,
  ) async {
    if (_apiKey.isEmpty) {
      return 'The AI assistant is not set up. Run the app with '
          '--dart-define-from-file=env.json.';
    }

    for (final model in _models) {
      try {
        final url = Uri.parse(
          "https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey",
        );

        final res = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {'text': instructions},
              ],
            },
            'contents': contents,
          }),
        );

        debugPrint("Model: $model → ${res.statusCode}");

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          return data['candidates'][0]['content']['parts'][0]['text'];
        }
      } catch (e) {
        debugPrint("Model failed: $model");
      }
    }
    return null;
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _isTyping) return;

    _ctrl.clear();

    setState(() {
      _msgs.add({'text': text, 'user': true});
      _isTyping = true;
    });

    _scrollToBottom();

    try {
      final today = DateTime.now();
      final recent = <String>{
        for (var i = 0; i < 7; i++)
          ...?activity.value[dayKey(
            DateTime(today.year, today.month, today.day - i),
          )],
      };
      final instructions = chatInstructions(
        location: place.value?.toString(),
        score: widget.answers.isEmpty ? null : liveScore(widget.answers),
        quizSummary: buildQuizSummary(widget.answers),
        biggestWins: [
          for (final step in buildActionPlan(
            _QuizScreenState.questions,
            widget.answers,
          ))
            '${step.question} now "${step.current}", could be "${step.target}"',
        ],
        recentActions: [
          for (final id in recent)
            if (actionById(id) case final action?) action.label,
        ],
      );

      // The first message is the app's own greeting; Gemini starts at the user.
      final contents = <Map<String, dynamic>>[
        for (final msg in _msgs.skip(1))
          {
            'role': msg['user'] ? 'user' : 'model',
            'parts': [
              {'text': msg['text']},
            ],
          },
      ];

      final reply = await _callGemini(instructions, contents);

      if (reply == null) {
        setState(() {
          _msgs.add({
            'text': 'AI servers are busy right now. Try again later.',
            'user': false,
          });
          _isTyping = false;
        });
      } else {
        setState(() {
          _msgs.add({'text': reply, 'user': false});
          _isTyping = false;
        });
      }
    } catch (e) {
      setState(() {
        _msgs.add({
          'text': 'Connection error. Please try again.',
          'user': false,
        });
        _isTyping = false;
      });
    }

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessageText(String text, bool isUser) {
    if (isUser) {
      return Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
      );
    }

    final lines = text.split('\n');
    final spans = <InlineSpan>[];

    for (int i = 0; i < lines.length; i++) {
      if (i > 0) spans.add(const TextSpan(text: '\n'));

      final line = lines[i];

      // Bullet point formatting
      if (line.trim().startsWith('•')) {
        spans.add(
          TextSpan(
            text: '$line\n',
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        );
        continue;
      }

      // Bold formatting using **text**
      final parts = line.split('**');

      for (int j = 0; j < parts.length; j++) {
        if (j % 2 == 1) {
          spans.add(
            TextSpan(
              text: parts[j],
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(
              text: parts[j],
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          );
        }
      }
    }

    return RichText(
      text: TextSpan(
        children: spans,
        style: DefaultTextStyle.of(context).style,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            itemCount: _msgs.length,
            itemBuilder: (_, i) {
              final isUser = _msgs[i]['user'] as bool;

              return Align(
                alignment: isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.82,
                  ),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? accent : Cozy.surface(context),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(22),
                      topRight: const Radius.circular(22),
                      bottomLeft: Radius.circular(isUser ? 22 : 6),
                      bottomRight: Radius.circular(isUser ? 6 : 22),
                    ),
                    border: Border.all(
                      color: isUser
                          ? Cozy.darken(accent, 0.15)
                          : Cozy.outline(context),
                      width: 2,
                    ),
                    boxShadow: Cozy.lip(
                      isUser ? Cozy.darken(accent) : Cozy.outline(context),
                      3,
                    ),
                  ),
                  child: _buildMessageText(_msgs[i]['text'], isUser),
                ),
              );
            },
          ),
        ),

        // Typing indicator
        if (_isTyping)
          Padding(
            padding: const EdgeInsets.only(left: 24, bottom: 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: Cozy.box(context, radius: 22),
                  child: Row(
                    children: [
                      _DotPulse(accent: colorNotifier.value, delay: 0),
                      const SizedBox(width: 4),
                      _DotPulse(accent: colorNotifier.value, delay: 200),
                      const SizedBox(width: 4),
                      _DotPulse(accent: colorNotifier.value, delay: 400),
                    ],
                  ),
                ),
              ],
            ),
          ),

        // Input bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(top: BorderSide(color: Cozy.muted)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  onSubmitted: (_) => _send(),
                  maxLines: null,
                  decoration: InputDecoration(
                    hintText: 'Ask about sustainability...',
                    hintStyle: TextStyle(color: Cozy.muted, fontSize: 14),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: accent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: _send,
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DotPulse extends StatefulWidget {
  final Color accent;
  final int delay;
  const _DotPulse({required this.accent, required this.delay});

  @override
  State<_DotPulse> createState() => _DotPulseState();
}

class _DotPulseState extends State<_DotPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _anim = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: widget.accent, shape: BoxShape.circle),
      ),
    );
  }
}

// ─── Settings Page ────────────────────────────────────────────────────────────
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionLabel('Appearance'),
          Card(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (_, mode, _) => SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                secondary: Icon(
                  mode == ThemeMode.dark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                ),
                title: const Text('Dark Mode'),
                subtitle: Text(
                  mode == ThemeMode.dark
                      ? 'Currently using dark theme'
                      : 'Currently using light theme',
                  style: const TextStyle(fontSize: 12),
                ),
                value: mode == ThemeMode.dark,
                onChanged: (v) =>
                    themeNotifier.value = v ? ThemeMode.dark : ThemeMode.light,
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Theme'),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final (name, color) in appPalettes)
                        _colorDot(color, name),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionLabel('Where you live'),
          Card(
            child: ValueListenableBuilder<Place?>(
              valueListenable: place,
              builder: (context, where, _) => ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(where?.toString() ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  await askPlace(context);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: Cozy.muted,
        letterSpacing: 1.2,
      ),
    ),
  );

  Widget _colorDot(Color color, String label) => GestureDetector(
    onTap: () => colorNotifier.value = color,
    child: Column(
      children: [
        ValueListenableBuilder<Color>(
          valueListenable: colorNotifier,
          builder: (_, current, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: current == color
                  ? Border.all(color: Cozy.ink, width: 4)
                  : null,
              boxShadow: Cozy.lip(Cozy.darken(color)),
            ),
            child: current == color
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );
}

// ─── About Page ───────────────────────────────────────────────────────────────
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About EcoTrack')),
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const SizedBox(height: 20),
            Container(
              width: 90,
              height: 90,
              decoration: const BoxDecoration(
                color: AppColors.greenSurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.eco_rounded,
                size: 48,
                color: AppColors.green,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'EcoTrack',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const Text(
              'v1.3.0',
              style: TextStyle(color: Cozy.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sustainability at your fingertips.',
              style: TextStyle(color: Cozy.muted),
            ),
            const Divider(height: 40),
            const Text(
              'EcoTrack uses smart analytics and AI to help you understand your carbon footprint. '
              'By tracking travel, diet, and energy habits, we provide the tools you need to make '
              'a positive impact on the planet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.7, color: Cozy.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Resources Page ───────────────────────────────────────────────────────────
void showSource(BuildContext context, Reading source) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(source.title),
      content: SelectableText(source.url),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: source.url));
            Navigator.pop(context);
          },
          child: const Text('Copy link'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// A small "read more" line under a quiz question.
class SourceNote extends StatelessWidget {
  final Reading source;
  const SourceNote(this.source, {super.key});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => showSource(context, source),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.menu_book_rounded, size: 16, color: Cozy.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Read why: ${source.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Cozy.muted),
            ),
          ),
        ],
      ),
    ),
  );
}

class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Sources & scoring')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CozyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How your score works', style: heading),
                const SizedBox(height: 8),
                const Text(
                  'Lower is better. Your quiz sets the starting score from 0 '
                  'to 100. Actions from the last 7 days then move it: at most '
                  '$dayLimit points in a day and $weekLimit in the week. Each '
                  'action counts once a day. These weights are estimates made '
                  'for this app, not a scientific measurement.',
                ),
                const SizedBox(height: 12),
                for (final a in ecoActions)
                  Text('${a.change > 0 ? '+' : ''}${a.change}   ${a.label}'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Further reading', style: heading),
          const SizedBox(height: 4),
          const Text(
            'The quiz questions were written for this app. These pages explain '
            'why each topic matters.',
            style: TextStyle(color: Cozy.muted),
          ),
          const SizedBox(height: 8),
          for (final source in {...questionSources})
            Card(
              child: ListTile(
                title: Text(source.title, style: const TextStyle(fontSize: 14)),
                onTap: () => showSource(context, source),
              ),
            ),
        ],
      ),
    );
  }
}

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  String _selectedRegion = 'Global';
  final List<String> _regions = ['Global', 'My country'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Query<Map<String, dynamic>> _buildQuery() {
    Query<Map<String, dynamic>> q = FirebaseFirestore.instance
        .collection('leaderboard')
        .orderBy('carbonScore', descending: false) // lower = better
        .limit(50);
    if (_selectedRegion != 'Global') {
      q = q.where('region', isEqualTo: place.value?.country ?? 'Unknown');
    }
    return q;
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('🌍 Leaderboard'),
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: accent,
          labelColor: accent,
          unselectedLabelColor: Cozy.muted,
          tabs: const [
            Tab(text: 'Rankings'),
            Tab(text: 'My Rank'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          // ── Tab 1: Global / Regional Rankings ───────────────────────────
          Column(
            children: [
              // Region filter chips
              SizedBox(
                height: 56,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  itemCount: _regions.length,
                  itemBuilder: (_, i) {
                    final selected = _selectedRegion == _regions[i];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_regions[i]),
                        selected: selected,
                        selectedColor: Cozy.tint(context, accent, 0.40),
                        onSelected: (_) =>
                            setState(() => _selectedRegion = _regions[i]),
                        labelStyle: TextStyle(
                          color: selected ? accent : Cozy.muted,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 13,
                        ),
                        side: BorderSide(color: selected ? accent : Cozy.muted),
                      ),
                    );
                  },
                ),
              ),

              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: _buildQuery().snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: CircularProgressIndicator(color: accent),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Error loading leaderboard.\nCheck Firestore rules.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Cozy.muted),
                        ),
                      );
                    }
                    final docs = snapshot.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.emoji_nature_rounded,
                              size: 56,
                              color: Cozy.muted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No players yet in this region!\nBe the first.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Cozy.muted),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: docs.length,
                      itemBuilder: (_, i) {
                        final data = docs[i].data() as Map<String, dynamic>;
                        final uid = docs[i].id;
                        final isMe = uid == myUid;
                        final score =
                            (data['carbonScore'] as num?)?.toInt() ?? 50;
                        final name =
                            data['displayName'] as String? ?? 'Eco Explorer';
                        final region = data['region'] as String? ?? 'Unknown';
                        final level = CarbonService.getAvatarLevel(score);
                        final rank = CarbonService.getAvatarTitle(level);
                        final icon = CarbonService.getAvatarIcon(level);

                        return _LeaderboardTile(
                          position: i + 1,
                          name: name,
                          score: score,
                          rank: rank,
                          region: region,
                          icon: icon,
                          isMe: isMe,
                          accent: accent,
                          isDark: isDark,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          // ── Tab 2: My Rank ───────────────────────────────────────────────
          _MyRankTab(accent: accent, isDark: isDark),
        ],
      ),
    );
  }
}

class _LeaderboardTile extends StatelessWidget {
  final int position;
  final String name, rank, region;
  final int score;
  final IconData icon;
  final bool isMe, isDark;
  final Color accent;

  const _LeaderboardTile({
    required this.position,
    required this.name,
    required this.score,
    required this.rank,
    required this.region,
    required this.icon,
    required this.isMe,
    required this.accent,
    required this.isDark,
  });

  Color get _medalColor {
    if (position == 1) return const Color(0xFFFFD700);
    if (position == 2) return const Color(0xFFC0C0C0);
    if (position == 3) return const Color(0xFFCD7F32);
    return Colors.transparent;
  }

  @override
  Widget build(BuildContext context) {
    final isTop3 = position <= 3;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + (position * 40)),
      curve: Curves.easeOut,
      builder: (_, val, child) => Opacity(
        opacity: val,
        child: Transform.translate(
          offset: Offset(0, (1 - val) * 20),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: Cozy.box(
          context,
          highlight: isMe ? accent : (isTop3 ? _medalColor : null),
          radius: 22,
        ),
        child: Row(
          children: [
            // Position badge
            SizedBox(
              width: 36,
              child: isTop3
                  ? Text(
                      position == 1
                          ? '🥇'
                          : position == 2
                          ? '🥈'
                          : '🥉',
                      style: const TextStyle(fontSize: 22),
                      textAlign: TextAlign.center,
                    )
                  : Text(
                      '#$position',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Cozy.muted,
                      ),
                      textAlign: TextAlign.center,
                    ),
            ),
            const SizedBox(width: 8),

            // Avatar icon
            Container(
              width: 42,
              height: 42,
              decoration: Cozy.dot(Cozy.tint(context, accent, 0.18)),
              child: Icon(icon, size: 22, color: accent),
            ),
            const SizedBox(width: 12),

            // Name + rank + region
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Cozy.tint(context, accent, 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'YOU',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$rank • $region',
                    style: const TextStyle(fontSize: 11, color: Cozy.muted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Score
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$score%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
                Text(
                  'carbon',
                  style: TextStyle(fontSize: 10, color: Cozy.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MyRankTab extends StatelessWidget {
  final Color accent;
  final bool isDark;
  const _MyRankTab({required this.accent, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) {
      return const Center(child: Text('Not signed in'));
    }

    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collection('leaderboard')
          .orderBy('carbonScore', descending: false)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: accent));
        }

        final docs = snapshot.data?.docs ?? [];
        final myIdx = docs.indexWhere((d) => d.id == myUid);
        final myRank = myIdx == -1 ? null : myIdx + 1;
        final myData = myIdx == -1
            ? null
            : docs[myIdx].data() as Map<String, dynamic>;
        final total = docs.length;

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Big rank display
            Center(
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: Cozy.dot(accent),
                child: Column(
                  children: [
                    Text(
                      myRank == null ? '—' : '#$myRank',
                      style: const TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    Text(
                      myRank == null ? 'Not ranked' : 'of $total players',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),

            if (myData != null) ...[
              _rankInfoRow(
                context,
                'Carbon Score',
                '${myData['carbonScore']}%',
                Icons.eco_rounded,
                accent,
              ),
              _rankInfoRow(
                context,
                'Eco Rank',
                myData['rank'] ?? '—',
                Icons.emoji_nature_rounded,
                accent,
              ),
              _rankInfoRow(
                context,
                'Region',
                myData['region'] ?? '—',
                Icons.location_on_outlined,
                accent,
              ),
              _rankInfoRow(
                context,
                'Percentile',
                myRank == null
                    ? '—'
                    : 'Top ${((myRank / total) * 100).toInt()}%',
                Icons.bar_chart_rounded,
                accent,
              ),
            ] else ...[
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 40,
                      color: Cozy.muted,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Complete the quiz to appear\non the leaderboard!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Cozy.muted),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _rankInfoRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: Cozy.box(
        context,
        highlight: accent,
        radius: 18,
        raised: false,
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 14),
          Text(label, style: const TextStyle(fontSize: 14)),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: accent,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> syncLeaderboard(List<int> answers) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || answers.isEmpty) return;
  await publishToLeaderboard(
    uid: user.uid,
    email: user.email ?? '',
    carbonScore: liveScore(answers),
    region: place.value?.country ?? 'Unknown',
  );
}

// ─── Call this after quiz completes (in _saveAndContinue) ─────────────────────
Future<void> publishToLeaderboard({
  required String uid,
  required String email,
  required int carbonScore,
  required String region,
}) async {
  final level = CarbonService.getAvatarLevel(carbonScore);
  final rank = CarbonService.getAvatarTitle(level);

  // Use first part of email as display name
  final displayName = email.split('@')[0];

  await FirebaseFirestore.instance.collection('leaderboard').doc(uid).set({
    'displayName': displayName,
    'carbonScore': carbonScore,
    'avatarLevel': level,
    'rank': rank,
    'region': region,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}

class ScoreUpdaterPage extends StatefulWidget {
  final List<int> answers;

  const ScoreUpdaterPage({super.key, required this.answers});

  @override
  State<ScoreUpdaterPage> createState() => _ScoreUpdaterPageState();
}

class _ScoreUpdaterPageState extends State<ScoreUpdaterPage>
    with SingleTickerProviderStateMixin {
  final _ctrl = TextEditingController();
  bool _loading = false;
  bool _done = false;
  int? _deltaPoints;
  String? _summary;
  List<String> _detectedHabits = [];
  late int _displayScore;
  late int _previousScore;
  late AnimationController _animCtrl;
  late Animation<double> _scaleAnim;

  static const _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String _model = "gemini-2.5-flash";
  // Quick-tap suggestion prompts
  static const _suggestions = [
    ('Took public transport', Icons.directions_bus_rounded),
    ('Walked or cycled', Icons.directions_walk_rounded),
    ('Ate a plant-based meal', Icons.eco_rounded),
    ('Skipped the AC', Icons.air_rounded),
    ('Separated my waste', Icons.delete_sweep_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _displayScore = liveScore(widget.answers);
    _previousScore = _displayScore;
    loadActivity().then((_) {
      if (mounted) setState(() => _displayScore = liveScore(widget.answers));
    });

    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnim = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.elasticOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _loading) return;

    if (_apiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI scoring needs a GEMINI_API_KEY.')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _done = false;
      _deltaPoints = null;
      _summary = null;
      _detectedHabits = [];
    });

    try {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$_apiKey',
      );

      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": logInstructions(text)},
              ],
            },
          ],
          "generationConfig": {
            "temperature": 0,
            "responseMimeType": "application/json",
          },
        }),
      );

      debugPrint('Gemini status: ${res.statusCode}');

      final data = jsonDecode(res.body);

      if (data == null ||
          data['candidates'] == null ||
          data['candidates'].isEmpty ||
          data['candidates'][0]['content'] == null) {
        throw Exception('Invalid AI response');
      }

      final rawText =
          data['candidates'][0]['content']['parts'][0]['text'] as String;

      // Strip any markdown fences just in case
      final clean = rawText
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();
      final parsed = jsonDecode(clean) as Map<String, dynamic>;

      final found = <String>{
        for (final id in parsed['actions'] as List<dynamic>? ?? [])
          if (actionById('$id') != null) '$id',
      };
      final summary = parsed['summary'] as String? ?? '';
      final habits = [for (final id in found) actionById(id)!.label];

      final before = liveScore(widget.answers);
      final today = _todayKey();
      final dayActions = {...?activity.value[today], ...found};
      await addLogActions(today, found, {
        'entry': text,
        'summary': summary,
        'pointsDelta': dayChange(dayActions),
      });
      final newScore = liveScore(widget.answers);
      final delta = newScore - before;
      await syncLeaderboard(widget.answers);

      setState(() {
        _deltaPoints = delta;
        _summary = summary;
        _detectedHabits = habits;
        _previousScore = before;
        _displayScore = newScore;
        _done = true;
        _loading = false;
      });
      _animCtrl.forward(from: 0);
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: $e',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Eco Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded),
            tooltip: 'How the score works',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SourcesPage()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          // ── Score Display ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: Cozy.solid(accent),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CARBON SCORE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<int>(
                        tween: IntTween(
                          begin: _previousScore,
                          end: _displayScore,
                        ),
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOut,
                        builder: (_, val, _) => Text(
                          '$val%',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1,
                          ),
                        ),
                      ),
                      const Text(
                        'Lower = more eco-friendly 🌿',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (_done && _deltaPoints != null)
                  ScaleTransition(
                    scale: _scaleAnim,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Cozy.darken(accent),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Cozy.darken(accent, 0.15)),
                      ),
                      child: Text(
                        _deltaPoints! <= 0
                            ? '${_deltaPoints}pts ✅'
                            : '+${_deltaPoints}pts ⚠️',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Result Card ───────────────────────────────────────────────
          if (_done) ...[
            AnimatedOpacity(
              opacity: _done ? 1 : 0,
              duration: const Duration(milliseconds: 500),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: Cozy.box(context, radius: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _deltaPoints! <= 0
                              ? Icons.check_circle_rounded
                              : Icons.info_rounded,
                          color: _deltaPoints! <= 0
                              ? Colors.green
                              : Colors.orange,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Analysis Complete',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_summary != null)
                      Text(
                        _summary!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: Cozy.muted,
                        ),
                      ),
                    if (_detectedHabits.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'HABITS DETECTED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Cozy.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _detectedHabits
                            .map(
                              (h) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: Cozy.box(
                                  context,
                                  highlight: accent,
                                  radius: 20,
                                  raised: false,
                                ),
                                child: Text(
                                  h,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ── Input Area ────────────────────────────────────────────────
          const Text(
            'What did you do today?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          TextField(
            controller: _ctrl,
            maxLines: 2,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'e.g. "Took the metro and had a veg lunch"',
              hintStyle: TextStyle(
                color: Cozy.muted,
                fontSize: 13,
                height: 1.5,
              ),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),

          // Quick-tap suggestions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, icon) in _suggestions)
                ActionChip(
                  avatar: Icon(icon, size: 16, color: accent),
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  backgroundColor: Cozy.tint(context, accent, 0.14),
                  side: BorderSide(
                    color: Cozy.tint(context, accent, 0.55),
                    width: 2,
                  ),
                  shape: const StadiumBorder(),
                  onPressed: () {
                    final current = _ctrl.text.trim();
                    _ctrl.text = current.isEmpty ? label : '$current. $label';
                    _ctrl.selection = TextSelection.collapsed(
                      offset: _ctrl.text.length,
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),

          Center(
            child: CozyButton(
              text: _loading ? 'Reading your day…' : "I'll update the score",
              icon: _loading
                  ? Icons.hourglass_top_rounded
                  : Icons.auto_awesome_rounded,
              color: accent,
              onTap: _submit,
            ),
          ),

          // ── Past Logs ─────────────────────────────────────────────────
          const SizedBox(height: 22),
          const Text(
            'Recent Logs',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _RecentLogsList(accent: accent, isDark: isDark),
        ],
      ),
    );
  }
}

class _RecentLogsList extends StatelessWidget {
  final Color accent;
  final bool isDark;
  const _RecentLogsList({required this.accent, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('habits')
          .doc(uid)
          .collection('logs')
          .orderBy('timestamp', descending: true)
          .limit(10)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              'No logs yet. Start by describing your day above!',
              style: TextStyle(color: Cozy.muted, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          );
        }

        return Column(
          children: snapshot.data!.docs
              .where((d) => (d.data() as Map)['entry'] != null)
              .take(3)
              .map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final delta = (data['pointsDelta'] as num?)?.toInt() ?? 0;
                final entry = data['entry'] as String? ?? '';
                final dateStr = doc.id; // YYYY-MM-DD

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: Cozy.box(context, radius: 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Cozy.tint(
                            context,
                            delta <= 0 ? Colors.green : Colors.orange,
                            0.2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          delta <= 0 ? '$delta' : '+$delta',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: delta <= 0 ? Colors.green : Colors.orange,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.length > 80
                                  ? '${entry.substring(0, 80)}...'
                                  : entry,
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dateStr,
                              style: TextStyle(fontSize: 11, color: Cozy.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              })
              .toList(),
        );
      },
    );
  }
}

class HabitTrackerPage extends StatefulWidget {
  const HabitTrackerPage({super.key});

  @override
  State<HabitTrackerPage> createState() => _HabitTrackerPageState();
}

class _HabitTrackerPageState extends State<HabitTrackerPage> {
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static const List<Map<String, dynamic>> _habits = [
    {
      'id': 'public_transport',
      'label': 'Public Transport',
      'icon': Icons.directions_bus_rounded,
      'points': 10,
      'desc': 'Metro, bus, or train today',
      'category': 'Transport',
    },
    {
      'id': 'walk_cycle',
      'label': 'Walk / Cycle',
      'icon': Icons.directions_walk_rounded,
      'points': 10,
      'desc': 'No motor vehicle for short trips',
      'category': 'Transport',
    },
    {
      'id': 'plant_meal',
      'label': 'Plant-Based Meal',
      'icon': Icons.eco_rounded,
      'points': 10,
      'desc': 'At least one vegetarian/vegan meal',
      'category': 'Diet',
    },
    {
      'id': 'no_delivery',
      'label': 'No Food Delivery',
      'icon': Icons.no_food_rounded,
      'points': 10,
      'desc': 'Cooked at home or ate at office',
      'category': 'Diet',
    },
    {
      'id': 'reusable',
      'label': 'Reusable Items',
      'icon': Icons.shopping_bag_outlined,
      'points': 10,
      'desc': 'Bag, bottle, or container today',
      'category': 'Waste',
    },
    {
      'id': 'segregate',
      'label': 'Waste Segregation',
      'icon': Icons.delete_sweep_rounded,
      'points': 10,
      'desc': 'Green + Blue bin separation',
      'category': 'Waste',
    },
    {
      'id': 'short_shower',
      'label': 'Short Shower',
      'icon': Icons.shower_rounded,
      'points': 10,
      'desc': 'Under 5 minutes',
      'category': 'Water',
    },
    {
      'id': 'lights_off',
      'label': 'Lights Off',
      'icon': Icons.lightbulb_outline_rounded,
      'points': 10,
      'desc': 'Switched off all unused lights',
      'category': 'Energy',
    },
    {
      'id': 'no_ac',
      'label': 'No / Low AC',
      'icon': Icons.air_rounded,
      'points': 10,
      'desc': 'Used fan or natural ventilation',
      'category': 'Energy',
    },
    {
      'id': 'mindful_purchase',
      'label': 'No Impulse Buy',
      'icon': Icons.remove_shopping_cart_outlined,
      'points': 10,
      'desc': 'Avoided unnecessary shopping',
      'category': 'Consumption',
    },
  ];

  String _selectedDay = '';
  Map<String, Set<String>> _weekData = {}; // day -> Set<habitId>
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = _todayAbbrev();
    _loadWeekData();
  }

  /// The Monday of this week, so a week's ticks stay in one document.
  String _weekKey() => 'week-${dayKey(_dateOf('Mon'))}';

  DateTime _dateOf(String day) {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - 1) + _days.indexOf(day),
    );
  }

  String _todayAbbrev() {
    const map = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return map[DateTime.now().weekday] ?? 'Mon';
  }

  bool _isDayInFuture(String day) {
    final todayIdx = _days.indexOf(_todayAbbrev());
    final dayIdx = _days.indexOf(day);
    return dayIdx > todayIdx;
  }

  Future<void> _loadWeekData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('habits')
          .doc(uid)
          .collection('weekly')
          .doc(_weekKey())
          .get();
      if (doc.exists) {
        final raw = doc.data()?['completedDays'] as Map<String, dynamic>? ?? {};
        setState(() {
          _weekData = raw.map(
            (k, v) => MapEntry(k, Set<String>.from(v as List)),
          );
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleHabit(String habitId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _isDayInFuture(_selectedDay)) return;

    setState(() {
      _weekData[_selectedDay] ??= {};
      if (_weekData[_selectedDay]!.contains(habitId)) {
        _weekData[_selectedDay]!.remove(habitId);
      } else {
        _weekData[_selectedDay]!.add(habitId);
      }
    });

    // Debounced Firestore save
    setState(() => _saving = true);
    try {
      final totalPoints = _calculateTotalPoints();
      await FirebaseFirestore.instance
          .collection('habits')
          .doc(uid)
          .collection('weekly')
          .doc(_weekKey())
          .set({
            'completedDays': _weekData.map((k, v) => MapEntry(k, v.toList())),
            'totalPoints': totalPoints,
            'weekStart': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      await setHabitActions(
        dayKey(_dateOf(_selectedDay)),
        _weekData[_selectedDay] ?? {},
      );
      final prefs = await SharedPreferences.getInstance();
      await syncLeaderboard([
        for (final a in prefs.getStringList('answers_$uid') ?? <String>[])
          int.parse(a),
      ]);
    } catch (e) {
      debugPrint('Could not save habits: $e');
    }
    if (mounted) setState(() => _saving = false);
  }

  int _calculateTotalPoints() {
    int total = 0;
    for (final dayHabits in _weekData.values) {
      for (final habitId in dayHabits) {
        final habit = _habits.firstWhere(
          (h) => h['id'] == habitId,
          orElse: () => {'points': 0},
        );
        total += (habit['points'] as int? ?? 0);
      }
    }
    return total;
  }

  int get _todayPoints {
    final todayHabits = _weekData[_selectedDay] ?? {};
    int total = 0;
    for (final habitId in todayHabits) {
      final habit = _habits.firstWhere(
        (h) => h['id'] == habitId,
        orElse: () => {'points': 0},
      );
      total += (habit['points'] as int? ?? 0);
    }
    return total;
  }

  int get _weeklyCompletionCount {
    return _weekData.values.expand((s) => s).length;
  }

  double get _weekProgress {
    final totalPossible = _days.length * _habits.length;
    return _weeklyCompletionCount / totalPossible;
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayHabits = _weekData[_selectedDay] ?? {};

    // Group habits by category
    final categories = <String, List<Map<String, dynamic>>>{};
    for (final h in _habits) {
      final cat = h['category'] as String;
      categories.putIfAbsent(cat, () => []).add(h);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Habits'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Cozy.muted,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(0),
        children: [
          // ── Weekly Summary Header ─────────────────────────────────────
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(20),
            decoration: Cozy.solid(accent),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'THIS WEEK',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 10,
                              letterSpacing: 2,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$_weeklyCompletionCount habits done',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_calculateTotalPoints()} eco points earned',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Text(
                          '$_todayPoints pts',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'today',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _weekProgress),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOut,
                    builder: (_, val, _) => LinearProgressIndicator(
                      value: val,
                      minHeight: 8,
                      backgroundColor: Cozy.darken(accent),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${(_weekProgress * 100).toInt()}% of week complete',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Day Selector ──────────────────────────────────────────────
          SizedBox(
            height: 72,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _days.length,
              itemBuilder: (_, i) {
                final day = _days[i];
                final isSelected = day == _selectedDay;
                final isToday = day == _todayAbbrev();
                final isFuture = _isDayInFuture(day);
                final dayHabits = _weekData[day] ?? {};
                final hasActivity = dayHabits.isNotEmpty;

                return GestureDetector(
                  onTap: isFuture
                      ? null
                      : () => setState(() => _selectedDay = day),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 52,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? accent : Cozy.surface(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? Cozy.darken(accent, 0.15)
                            : (isToday ? accent : Cozy.outline(context)),
                        width: 2,
                      ),
                      boxShadow: Cozy.lip(
                        isSelected
                            ? Cozy.darken(accent)
                            : Cozy.outline(context),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          day,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : isFuture
                                ? Cozy.muted
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (hasActivity && !isFuture)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white : accent,
                              shape: BoxShape.circle,
                            ),
                          )
                        else
                          SizedBox(width: 6, height: 6),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // ── Day label ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  _selectedDay == _todayAbbrev()
                      ? 'Today — $_selectedDay'
                      : _selectedDay,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Cozy.tint(context, accent, 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${todayHabits.length} / ${_habits.length} done',
                    style: TextStyle(
                      fontSize: 11,
                      color: accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_isDayInFuture(_selectedDay)) ...[
                  const SizedBox(width: 8),
                  Text(
                    '(future)',
                    style: TextStyle(fontSize: 11, color: Cozy.muted),
                  ),
                ],
              ],
            ),
          ),

          // ── Habits by Category ────────────────────────────────────────
          ...categories.entries.map((entry) {
            final catName = entry.key;
            final catHabits = entry.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    catName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      color: Cozy.muted,
                    ),
                  ),
                ),
                ...catHabits.map((habit) {
                  final habitId = habit['id'] as String;
                  final isChecked = todayHabits.contains(habitId);
                  final isFuture = _isDayInFuture(_selectedDay);

                  return _HabitTile(
                    habit: habit,
                    isChecked: isChecked,
                    isFuture: isFuture,
                    accent: accent,
                    isDark: isDark,
                    onTap: () => _toggleHabit(habitId),
                  );
                }),
              ],
            );
          }),

          const SizedBox(height: 24),

          // ── Weekly Heatmap ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text(
              'Weekly Heatmap',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          _WeeklyHeatmap(
            days: _days,
            weekData: _weekData,
            habits: _habits,
            accent: accent,
            isDark: isDark,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _HabitTile extends StatelessWidget {
  final Map<String, dynamic> habit;
  final bool isChecked, isFuture, isDark;
  final Color accent;
  final VoidCallback onTap;

  const _HabitTile({
    required this.habit,
    required this.isChecked,
    required this.isFuture,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isFuture ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        padding: const EdgeInsets.all(14),
        decoration: Cozy.box(
          context,
          highlight: isChecked ? accent : null,
          radius: 22,
        ),
        child: Row(
          children: [
            // Habit icon
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 44,
              height: 44,
              decoration: Cozy.dot(
                Cozy.tint(
                  context,
                  accent,
                  isChecked ? 0.3 : (isFuture ? 0.05 : 0.15),
                ),
              ),
              child: Icon(
                habit['icon'] as IconData,
                size: 20,
                color: isChecked ? accent : (isFuture ? Cozy.muted : accent),
              ),
            ),
            const SizedBox(width: 14),

            // Label + desc
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit['label'] as String,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isFuture ? Cozy.muted : null,
                      decoration: isChecked && !isFuture
                          ? TextDecoration.none
                          : null,
                    ),
                  ),
                  Text(
                    habit['desc'] as String,
                    style: TextStyle(fontSize: 12, color: Cozy.muted),
                  ),
                ],
              ),
            ),

            // Points badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isChecked
                    ? Cozy.tint(context, accent, 0.30)
                    : Cozy.outline(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${actionById(habit['id'] as String)!.change} score',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isChecked ? accent : Cozy.muted,
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Checkbox
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isChecked ? accent : Colors.transparent,
                border: Border.all(
                  color: isChecked
                      ? accent
                      : (isFuture ? Cozy.outline(context) : Cozy.muted),
                  width: 2,
                ),
              ),
              child: isChecked
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Colors.white,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyHeatmap extends StatelessWidget {
  final List<String> days;
  final Map<String, Set<String>> weekData;
  final List<Map<String, dynamic>> habits;
  final Color accent;
  final bool isDark;

  const _WeeklyHeatmap({
    required this.days,
    required this.weekData,
    required this.habits,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: Cozy.box(context, radius: 22),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: days.map((day) {
              final count = weekData[day]?.length ?? 0;
              final intensity = count / habits.length;

              return Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: intensity == 0
                          ? Cozy.tint(context, accent, 0.12)
                          : intensity < 0.33
                          ? Cozy.tint(context, accent, 0.50)
                          : intensity < 0.66
                          ? accent
                          : accent,
                    ),
                    child: Center(
                      child: Text(
                        count > 0 ? '$count' : '',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: intensity > 0.5 ? Colors.white : accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    day,
                    style: const TextStyle(fontSize: 11, color: Cozy.muted),
                  ),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Less ',
                style: TextStyle(fontSize: 11, color: Cozy.muted),
              ),
              ...List.generate(5, (i) {
                return Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: Cozy.tint(context, accent, 0.1 + (i * 0.18)),
                  ),
                );
              }),
              const Text(
                ' More',
                style: TextStyle(fontSize: 11, color: Cozy.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
