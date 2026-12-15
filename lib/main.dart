import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'providers/buyers_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/language_provider.dart';
import 'providers/rates_provider.dart';
import 'providers/reports_provider.dart';
import 'providers/sales_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/set_new_password_screen.dart';
import 'services/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Never let a startup failure leave the user staring at a blank screen:
  // log it (visible in logcat / Play Console vitals) and keep rendering.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FLUTTER ERROR: ${details.exceptionAsString()}');
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('UNCAUGHT ERROR: $error\n$stack');
    return true;
  };

  // Draw the first frame immediately. Supabase is initialised inside the
  // widget tree (see [_FishAppState._bootstrap]) so a slow or failing network
  // can never prevent the app from starting.
  runApp(const FishApp());
}

class FishApp extends StatefulWidget {
  const FishApp({super.key});

  @override
  State<FishApp> createState() => _FishAppState();
}

class _FishAppState extends State<FishApp> {
  late final Future<void> _bootstrap;
  StreamSubscription<AuthState>? _authSubscription;

  /// True while the app has an open password-recovery session, i.e. the user
  /// arrived from the reset link in their email.
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _bootstrap = _bootstrapSupabase();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _bootstrapSupabase() async {
    if (!Env.hasSupabaseConfig) return;
    try {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabaseAnonKey,
      ).timeout(const Duration(seconds: 20));
    } catch (error, stack) {
      // Cloud backup/restore will report as unavailable; the app still runs.
      debugPrint('Supabase init failed: $error\n$stack');
    }

    // Opening the reset link in the email signs the user in with a recovery
    // session and emits [AuthChangeEvent.passwordRecovery].
    _authSubscription = AuthService.instance.authEvents.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery && mounted) {
        setState(() => _recovering = true);
      }
    });
  }

  void _finishRecovery() {
    setState(() => _recovering = false);
  }

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF0D9488); // teal

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => RatesProvider()),
        ChangeNotifierProvider(create: (_) => SalesProvider()),
        ChangeNotifierProvider(create: (_) => ReportsProvider()),
        ChangeNotifierProvider(create: (_) => FinanceProvider()),
        ChangeNotifierProvider(create: (_) => BuyersProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: MaterialApp(
        title: 'LEE Sale Monitor',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: seedColor),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(centerTitle: false),
          cardTheme: CardThemeData(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
          ),
        ),
        home: FutureBuilder<void>(
          future: _bootstrap,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _StartupSplash();
            }
            if (_recovering) {
              return SetNewPasswordScreen(onDone: _finishRecovery);
            }
            return const AuthGate();
          },
        ),
      ),
    );
  }
}

/// Minimal splash shown while Supabase starts up. It deliberately depends on
/// nothing but Flutter itself so it always renders.
class _StartupSplash extends StatelessWidget {
  const _StartupSplash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.storefront_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            const SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows [LoginScreen] when signed out and [HomeScreen] when signed in, switching
/// automatically whenever the Supabase auth state changes (sign in, sign out, or
/// an expired session).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.data == null) {
          return const LoginScreen();
        }
        return const HomeScreen();
      },
    );
  }
}
