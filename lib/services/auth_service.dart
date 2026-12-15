import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around Supabase Authentication (email/password).
/// Accounts for staff are created by the business owner in the Supabase
/// Dashboard (Authentication → Users) or via the app's sign-up flow.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  SupabaseClient? _client() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Stream<AuthState> get _authStateChanges {
    final client = _client();
    if (client == null) {
      return const Stream<AuthState>.empty();
    }
    return client.auth.onAuthStateChange;
  }

  /// Emits the current user (or null) whenever auth state changes.
  Stream<User?> get authStateChanges =>
      _authStateChanges.map((state) => state.session?.user);

  User? get currentUser {
    final client = _client();
    if (client == null) return null;
    return client.auth.currentUser;
  }

  String? get currentUid {
    final client = _client();
    if (client == null) return null;
    return client.auth.currentUser?.id;
  }

  Future<void> signIn({required String email, required String password}) async {
    final client = _client();
    if (client == null) {
      throw StateError('Supabase is not initialized.');
    }
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signUp({required String email, required String password}) async {
    final client = _client();
    if (client == null) {
      throw StateError('Supabase is not initialized.');
    }
    await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    final client = _client();
    if (client == null) return;
    await client.auth.signOut();
  }

  /// Maps a Supabase auth error to a short, user-facing message.
  String messageForError(Object error) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('invalid login') || msg.contains('invalid_credentials')) {
      return 'No account found with that email and password.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Please confirm your email before signing in.';
    }
    if (msg.contains('already registered') || msg.contains('already exists')) {
      return 'An account with this email already exists. Try signing in.';
    }
    if (msg.contains('invalid email') || msg.contains('email_address_invalid')) {
      return 'That email address looks invalid.';
    }
    if (msg.contains('password')) {
      return 'Password is too weak. Use at least 6 characters.';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'No internet connection. Please check your network and try again.';
    }
    return 'Sign in failed. Please try again.';
  }
}
