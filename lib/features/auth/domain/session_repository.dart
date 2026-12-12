enum AccessState { localDemo, signedOut, signedIn, passwordRecovery }

abstract interface class SessionRepository {
  AccessState get current;
  Stream<AccessState> get changes;
}

abstract interface class AccountRepository implements SessionRepository {
  bool get googleAvailable;
  Future<void> startGoogle();
  String? get displayName;
  String? get userId;
  Future<void> signIn(String email, String password);

  /// Returns true when email confirmation is required.
  Future<bool> register(String name, String email, String password);
  Future<void> requestPhoneCode(String phone, {String? registrationName});
  Future<void> verifyPhoneCode(String phone, String token);
  Future<void> requestReset(String email);
  Future<void> changePassword(String password);
  Future<void> signOut();
}

class AccountFailure implements Exception {
  const AccountFailure(this.message);
  final String message;
}
