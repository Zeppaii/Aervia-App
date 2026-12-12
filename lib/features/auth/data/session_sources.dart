import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/session_repository.dart';

class DemoSession implements SessionRepository {
  const DemoSession();
  @override
  AccessState get current => AccessState.localDemo;
  @override
  Stream<AccessState> get changes => const Stream.empty();
}

class SupabaseSession implements AccountRepository {
  SupabaseSession(
    this._auth, {
    this.googleAvailable = const bool.fromEnvironment(
      'AERVIA_GOOGLE_AUTH_ENABLED',
    ),
  });
  @override
  final bool googleAvailable;
  @override
  Future<void> startGoogle() => _call(() async {
    if (!googleAvailable) throw const AccountFailure('Google belum tersedia.');
    final launched = await _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: callback,
      queryParams: {'prompt': 'select_account'},
    );
    if (!launched) {
      throw const AccountFailure('Halaman masuk Google tidak dapat dibuka.');
    }
  });
  final GoTrueClient _auth;
  static String get callback => kIsWeb
      ? Uri.base.resolve('/').toString()
      : 'dev.aervia.app://auth/callback';
  bool _recovering = false;
  @override
  String? get userId => _auth.currentUser?.id;
  @override
  String? get displayName {
    final name = _auth.currentUser?.userMetadata?['full_name'];
    return name is String && name.trim().isNotEmpty ? name.trim() : null;
  }

  @override
  AccessState get current => _auth.currentSession?.isExpired != false
      ? AccessState.signedOut
      : _recovering
      ? AccessState.passwordRecovery
      : AccessState.signedIn;
  @override
  Stream<AccessState> get changes => _auth.onAuthStateChange.map((state) {
    if (state.event == AuthChangeEvent.passwordRecovery) _recovering = true;
    if (state.session == null ||
        state.event == AuthChangeEvent.signedOut ||
        state.event == AuthChangeEvent.userUpdated) {
      _recovering = false;
    }
    return state.session?.isExpired != false
        ? AccessState.signedOut
        : _recovering
        ? AccessState.passwordRecovery
        : AccessState.signedIn;
  });
  Future<T> _call<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthException catch (e) {
      throw AccountFailure(switch (e.code) {
        'invalid_credentials' => 'Email atau kata sandi keliru.',
        'email_not_confirmed' => 'Konfirmasi alamat email sebelum masuk.',
        'otp_expired' => 'Kode tidak sesuai atau sudah kedaluwarsa.',
        'phone_provider_disabled' || 'sms_send_failed' =>
          'Layanan SMS belum tersedia. Gunakan email atau coba lagi nanti.',
        'over_sms_send_rate_limit' =>
          'Tunggu sebentar sebelum meminta kode baru.',
        'weak_password' => 'Pilih kata sandi yang lebih kuat.',
        'same_password' => 'Pilih kata sandi yang berbeda dari sebelumnya.',
        'over_email_send_rate_limit' || 'over_request_rate_limit' =>
          'Terlalu banyak permintaan. Coba lagi nanti.',
        _ => 'Permintaan akun belum berhasil. Periksa isian dan koneksi, lalu coba lagi.',
      });
    }
  }

  @override
  Future<void> signIn(String email, String password) => _call(() async {
    await _auth.signInWithPassword(email: email, password: password);
  });
  @override
  Future<bool> register(String name, String email, String password) =>
      _call(() async {
        final response = await _auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: callback,
          data: {'full_name': name},
        );
        return response.session == null;
      });
  @override
  Future<void> requestPhoneCode(String phone, {String? registrationName}) =>
      _call(
        () => _auth.signInWithOtp(
          phone: phone,
          shouldCreateUser: registrationName != null,
          data: registrationName == null
              ? null
              : {'full_name': registrationName},
        ),
      );
  @override
  Future<void> verifyPhoneCode(String phone, String token) => _call(() async {
    await _auth.verifyOTP(phone: phone, token: token, type: OtpType.sms);
  });
  @override
  Future<void> requestReset(String email) =>
      _call(() => _auth.resetPasswordForEmail(email, redirectTo: callback));
  @override
  Future<void> changePassword(String password) => _call(() async {
    await _auth.updateUser(UserAttributes(password: password));
  });
  @override
  Future<void> signOut() => _call(() => _auth.signOut());
}
