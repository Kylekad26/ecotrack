import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/cozy.dart';
import 'widgets/menu_button.dart';
import 'widgets/tab_bar.dart';
import 'screens/action_plan_page.dart';
import 'log_history.dart';
import 'about_you.dart';
import 'challenges.dart';
import 'public_name.dart';
import 'reminder.dart';
import 'screens/shell.dart';
export 'screens/shell.dart' show DashboardScreen;
import 'gemini.dart';
import 'package:url_launcher/url_launcher.dart';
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
                            child: ClipOval(
                              child: Image(
                                image: AssetImage('assets/images/app_icon.png'),
                                width: 112,
                                height: 112,
                              ),
                            ),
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
  Map<String, String> _about = {};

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
    // Keeps earlier choices for anything skipped on a retake.
    loadAboutYou().then((_) => _about = {...aboutYou.value, ..._about});
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  int get _total => questions.length + aboutQuestions.length;

  /// [i] is the chosen option, or null for a skipped optional question.
  Future<void> _onAnswer(int? i) async {
    if (_animCtrl.isAnimating) return;
    await _animCtrl.reverse();
    if (!mounted) return;
    if (idx < questions.length) {
      ans.add(i!);
    } else if (i != null) {
      final q = aboutQuestions[idx - questions.length];
      _about[q.id] = q.options[i];
    }
    if (idx < _total - 1) {
      setState(() => idx++);
      _animCtrl.forward();
      return;
    }
    await saveAboutYou(_about);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => ResultScreen(answers: ans)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final extra = idx < questions.length
        ? null
        : aboutQuestions[idx - questions.length];
    final text = extra?.text ?? questions[idx].text;
    final options = extra?.options ?? questions[idx].options;
    final progress = (idx + 1) / _total;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eco Assessment'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${idx + 1} / $_total',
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
                        extra == null
                            ? 'Question ${idx + 1}'
                            : 'About you · optional',
                        style: TextStyle(
                          fontSize: 12,
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (extra == null)
                      SourceNote(questionSources[idx])
                    else
                      const Text(
                        'Does not change your score. Stays on this phone and '
                        'is sent to the AI when you chat.',
                        style: TextStyle(fontSize: 12, color: Cozy.muted),
                      ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.separated(
                        itemCount: options.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => _OptionTile(
                          label: options[i],
                          number: i + 1,
                          accent: accent,
                          onTap: () => _onAnswer(i),
                        ),
                      ),
                    ),
                    if (extra != null)
                      Center(
                        child: TextButton(
                          onPressed: () => _onAnswer(null),
                          child: const Text('Skip'),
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

/// The quiz questions, for screens outside this file.
const List<Question> quizQuestions = _QuizScreenState.questions;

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
      carbonScore: liveScore(widget.answers),
      region: place.value?.country ?? 'Unknown',
    );

    if (!context.mounted) return;

    setState(() => _saving = false);

    await loadAboutYou();
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => DashboardScreen(answers: widget.answers),
      ),
      (r) => r.isFirst,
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
/// A question another screen wants the chat to ask. The dashboard switches to
/// the chat, which sends it.
final ValueNotifier<String?> chatQuestion = ValueNotifier(null);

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

    return Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('Carbon Dashboard'),
      ),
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
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('My Eco Avatar'),
      ),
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
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('My Profile'),
      ),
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
                  value: '${challengesWon(activity.value, DateTime.now())}',
                  label: 'Challenges won',
                  icon: Icons.emoji_events_rounded,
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
            icon: Icons.emoji_events_rounded,
            title: 'Challenge winner',
            desc: 'Finished a weekly challenge',
            unlocked: challengesWon(activity.value, DateTime.now()) > 0,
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

  /// Opens the Track tab.
  const SuggestionsPage({super.key, required this.answers});

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  bool showTips = false;

  @override
  void initState() {
    super.initState();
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
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const ChallengeCard(),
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
          Center(
            child: CozyButton(
              text: 'Find local help',
              icon: Icons.travel_explore_rounded,
              color: accent,
              onTap: () {
                Navigator.pop(context);
                chatQuestion.value =
                    'Find local projects or services near me for: $title';
              },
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _addBotMessage(_buildGreeting());
      chatQuestion.addListener(_takeQuestion);
      _takeQuestion();
    });
  }

  @override
  void dispose() {
    chatQuestion.removeListener(_takeQuestion);
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Sends a question handed over by another screen.
  Future<void> _takeQuestion() async {
    final question = chatQuestion.value;
    if (question == null) return;
    chatQuestion.value = null;
    await loadPlace();
    if (!mounted) return;
    _ctrl.text = question;
    await _send();
  }

  String _buildGreeting() {
    final sb = StringBuffer();
    sb.write('Hi! I\'m your Eco Assistant 🌱\n\n');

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

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _isTyping) return;
    if (!aiAvailable) {
      _addBotMessage(
        'The AI assistant is not set up. Run the app with '
        '--dart-define-from-file=env.json.',
      );
      return;
    }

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
        about: aboutLines(),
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

      final reply = await askGemini({
        'systemInstruction': {
          'parts': [
            {'text': instructions},
          ],
        },
        'contents': contents,
      }, search: true);
      if (!mounted) return;

      setState(() {
        _msgs.add({
          'text': reply?.text ?? 'AI servers are busy right now. Try later.',
          'user': false,
          'links': reply?.links,
          'searches': reply?.searches,
        });
        _isTyping = false;
      });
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMessageText(_msgs[i]['text'], isUser),
                      _SearchLinks(
                        links: _msgs[i]['links'] as List<WebLink>?,
                        searches: _msgs[i]['searches'] as List<String>?,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        if (!_isTyping)
          ActionChip(
            avatar: const Icon(Icons.travel_explore_rounded, size: 18),
            label: const Text('Find local projects'),
            shape: const StadiumBorder(),
            onPressed: () async {
              if (place.value == null) await askPlace(context);
              if (place.value == null || !mounted) return;
              _ctrl.text = 'Find local environmental projects I can join';
              await _send();
            },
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

Future<void> openLink(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the link.')),
    );
  }
}

/// The pages behind a searched answer. Google asks apps that use its search to
/// offer the searches too.
class _SearchLinks extends StatelessWidget {
  final List<WebLink>? links;
  final List<String>? searches;
  const _SearchLinks({this.links, this.searches});

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final link in links ?? const <WebLink>[])
        (Icons.open_in_new_rounded, link.title, Uri.parse(link.url)),
      for (final query in (searches ?? const <String>[]).take(2))
        (
          Icons.search_rounded,
          query,
          Uri.https('www.google.com', '/search', {'q': query}),
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (icon, label, url) in chips)
            ActionChip(
              avatar: Icon(icon, size: 16),
              label: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              shape: const StadiumBorder(),
              onPressed: () => openLink(context, url),
            ),
        ],
      ),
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
/// Forgets this user's answers on this phone and returns to the sign-in page.
Future<void> signOut(BuildContext context) async {
  final root = Navigator.of(context, rootNavigator: true);
  final prefs = await SharedPreferences.getInstance();
  final uid = FirebaseAuth.instance.currentUser?.uid;
  await prefs.remove('answers_$uid');
  activity.value = {};
  place.value = null;
  aboutYou.value = {};
  root.popUntil((r) => r.isFirst);
  await FirebaseAuth.instance.signOut();
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Settings'),
      ),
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
          _sectionLabel('Leaderboard'),
          const LeaderboardNameCard(),
          const SizedBox(height: 24),
          _sectionLabel('Reminder'),
          const ReminderTile(),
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
          const SizedBox(height: 24),
          _sectionLabel('Account'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              subtitle: const Text(
                'Clears your quiz from this phone',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () => signOut(context),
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
          builder: (_, current, _) => DottedRing(
            color: current == color ? color : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,

                boxShadow: Cozy.lip(Cozy.darken(color)),
              ),
              child: current == color
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );
}

// ─── About Page ───────────────────────────────────────────────────────────────
class LeaderboardNameCard extends StatefulWidget {
  const LeaderboardNameCard({super.key});

  @override
  State<LeaderboardNameCard> createState() => _LeaderboardNameCardState();
}

class _LeaderboardNameCardState extends State<LeaderboardNameCard> {
  final _name = TextEditingController();
  bool _listed = true;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    loadPublicName(uid).then((me) {
      if (!mounted) return;
      setState(() {
        _name.text = me.name;
        _listed = me.listed;
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    await savePublicName(_name.text, listed: _listed);
    var message = 'Saved';
    try {
      await syncLeaderboard(await savedAnswers());
    } catch (e) {
      debugPrint('Could not update the leaderboard: $e');
      message = 'Saved on this phone; the leaderboard could not be updated.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => CozyCard(
    child: Column(
      children: [
        TextField(
          controller: _name,
          maxLength: maxNameLength,
          decoration: const InputDecoration(labelText: 'Name others see'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show me on the leaderboard'),
          value: _listed,
          onChanged: (on) {
            setState(() => _listed = on);
            _save();
          },
        ),
        ElevatedButton(onPressed: _save, child: const Text('Save name')),
      ],
    ),
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _features = [
    (Icons.lightbulb_rounded, 'Tips', 'Guides picked for where you live.'),
    (Icons.check_circle_rounded, 'Track', 'Tap what you did, or describe it.'),
    (Icons.bar_chart_rounded, 'Progress', 'Your week and biggest sources.'),
    (Icons.forum_rounded, 'Chat', 'Ask questions and find local projects.'),
    (Icons.menu_rounded, 'Menu', 'Badges, leaderboard and settings.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: menuLeading(context),
      title: const Text('About EcoTrack'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(
          child: ClipOval(
            child: Image(
              image: AssetImage('assets/images/app_icon.png'),
              width: 96,
              height: 96,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'EcoTrack',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Estimate your carbon footprint, build better habits and find '
          'ways to act where you live.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Cozy.muted),
        ),
        const SizedBox(height: 20),
        for (final (i, (icon, title, text)) in _features.indexed)
          Card(
            child: ListTile(
              leading: CozyBubble(icon, i),
              title: Text(title),
              subtitle: Text(text),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'Your score is an estimate made for learning, not a scientific '
          'measurement. AI answers can be wrong; check important facts.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Cozy.muted, fontSize: 12),
        ),
      ],
    ),
  );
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
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Sources & scoring'),
      ),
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

class _LeaderboardPageState extends State<LeaderboardPage> {
  bool _myCountry = false;

  // Filtered on the phone, so no extra Firestore index is needed.
  final _rows = FirebaseFirestore.instance
      .collection('leaderboard')
      .orderBy('carbonScore') // lower is better
      .snapshots();

  @override
  Widget build(BuildContext context) {
    final accent = colorNotifier.value;
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        leading: menuLeading(context),
        title: const Text('Leaderboard'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _rows,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Could not load the leaderboard.',
                style: TextStyle(color: Cozy.muted),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator(color: accent));
          }
          final docs = [
            for (final doc in snapshot.data!.docs)
              if (!_myCountry || doc.data()['region'] == place.value?.country)
                doc,
          ];
          final mine = docs.indexWhere((d) => d.id == myUid);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _standing(accent, mine, docs.length),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  backgroundColor: Cozy.surface(context),
                  selectedBackgroundColor: accent,
                  selectedForegroundColor: Colors.white,
                  side: BorderSide(color: Cozy.outline(context), width: 2),
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text('World')),
                  ButtonSegment(value: true, label: Text('My country')),
                ],
                selected: {_myCountry},
                onSelectionChanged: (s) => setState(() => _myCountry = s.first),
              ),
              const SizedBox(height: 14),
              if (docs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Nobody here yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Cozy.muted),
                  ),
                ),
              for (var i = 0; i < docs.length && i < 50; i++)
                _LeaderboardTile(
                  position: i + 1,
                  data: docs[i].data(),
                  isMe: docs[i].id == myUid,
                  accent: accent,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _standing(Color accent, int mine, int total) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: Cozy.solid(accent),
    child: Row(
      children: [
        Text(
          mine < 0 ? '—' : '#${mine + 1}',
          style: const TextStyle(
            fontFamily: Cozy.headingFont,
            fontSize: 40,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Text(
            mine < 0
                ? 'You are not listed here.'
                : 'Your place out of $total.\nA lower score ranks higher.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

class _LeaderboardTile extends StatelessWidget {
  final int position;
  final Map<String, dynamic> data;
  final bool isMe;
  final Color accent;

  const _LeaderboardTile({
    required this.position,
    required this.data,
    required this.isMe,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final score = (data['carbonScore'] as num?)?.toInt() ?? 50;
    final title = CarbonService.getAvatarTitle(
      CarbonService.getAvatarLevel(score),
    );
    // Shades of the theme colour only: full for first, lighter for the next two.
    final (fill, ink) = switch (position) {
      1 => (accent, Colors.white),
      2 || 3 => (Cozy.tint(context, accent, 0.30), accent),
      _ => (Cozy.outline(context), Cozy.muted),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: Cozy.box(
        context,
        highlight: isMe ? accent : null,
        radius: 20,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: Cozy.dot(fill),
            child: Text(
              '$position',
              style: TextStyle(fontWeight: FontWeight.bold, color: ink),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data['displayName'] ?? 'Eco Explorer'}'
                  '${isMe ? ' (you)' : ''}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Cozy.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$score%',
            style: TextStyle(
              fontFamily: Cozy.headingFont,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// The quiz answers saved on this phone for the signed-in user.
Future<List<int>> savedAnswers() async {
  final prefs = await SharedPreferences.getInstance();
  final uid = FirebaseAuth.instance.currentUser?.uid;
  return [
    for (final a in prefs.getStringList('answers_$uid') ?? const <String>[])
      int.tryParse(a) ?? 0,
  ];
}

Future<void> syncLeaderboard(List<int> answers) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || answers.isEmpty) return;
  await publishToLeaderboard(
    uid: user.uid,
    carbonScore: liveScore(answers),
    region: place.value?.country ?? 'Unknown',
  );
}

// ─── Call this after quiz completes (in _saveAndContinue) ─────────────────────
Future<void> publishToLeaderboard({
  required String uid,
  required int carbonScore,
  required String region,
}) async {
  final level = CarbonService.getAvatarLevel(carbonScore);
  final rank = CarbonService.getAvatarTitle(level);

  final me = await loadPublicName(uid);
  final row = FirebaseFirestore.instance.collection('leaderboard').doc(uid);
  if (!me.listed) {
    await row.delete();
    return;
  }

  await row.set({
    'displayName': me.name,
    'carbonScore': carbonScore,
    'avatarLevel': level,
    'rank': rank,
    'region': region,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}
