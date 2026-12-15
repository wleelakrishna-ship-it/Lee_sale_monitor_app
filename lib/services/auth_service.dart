import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around Supabase Authentication (email/password).
/// Accounts for staff are created by the business owner in the Supabase
/// Dashboard (Authentication → Users) or via the app's sign-up flow.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  /// Deep link Supabase redirects to after the user taps the password reset
  /// link in their email.
  ///
  /// This exact URL must be added to
  /// **Supabase Dashboard → Authentication → URL Configuration → Redirect URLs**
  /// or Supabase will silently ignore it and send the user to the Site URL.
  static const String passwordRecoveryRedirect =
      'leesalemonitor://reset-password';

  SupabaseClient? _client() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get isInitialized => _client() != null;

  Stream<AuthState> get _authStateChanges {
    final client = _client();
    if (client == null) {
      return const Stream<AuthState>.empty();
    }
    return client.auth.onAuthStateChange;
  }

  /// Raw auth events, including [AuthChangeEvent.passwordRecovery] which fires
  /// when the app is opened from a password reset link.
  Stream<AuthState> get authEvents => _authStateChanges;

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

  /// Sends the password reset email. The email contains both a reset link and,
  /// when the Supabase "Reset Password" template includes `{{ .Token }}`, a
  /// 6-digit code the user can type into the app instead.
  Future<void> sendPasswordResetEmail(String email) async {
    final client = _client();
    if (client == null) {
      throw StateError('Supabase is not initialized.');
    }
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: passwordRecoveryRedirect,
    );
  }

  /// Completes a reset using the 6-digit code from the reset email. On success
  /// the user is signed in with a short-lived recovery session.
  Future<void> verifyRecoveryCode({
    required String email,
    required String code,
  }) async {
    final client = _client();
    if (client == null) {
      throw StateError('Supabase is not initialized.');
    }
    await client.auth.verifyOTP(
      type: OtpType.recovery,
      email: email.trim(),
      token: code.trim(),
    );
  }

  /// Sets a new password for the signed-in (or recovery) user.
  Future<void> updatePassword(String newPassword) async {
    final client = _client();
    if (client == null) {
      throw StateError('Supabase is not initialized.');
    }
    await client.auth.updateUser(UserAttributes(password: newPassword));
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

  /// Maps errors raised while sending a reset email or applying a new password.
  String messageForResetError(Object error) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('rate limit') || msg.contains('too many')) {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    if (msg.contains('token has expired') ||
        msg.contains('invalid') && msg.contains('token')) {
      return 'That code has expired. Request a new reset email.';
    }
    if (msg.contains('should be different') || msg.contains('same password')) {
      return 'Please choose a password different from the current one.';
    }
    if (msg.contains('password')) {
      return 'Password is too weak. Use at least 6 characters.';
    }
    if (msg.contains('invalid email') || msg.contains('email_address_invalid')) {
      return 'That email address looks invalid.';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'No internet connection. Please check your network and try again.';
    }
    return 'Something went wrong. Please try again.';
  }
}
