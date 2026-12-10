import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/session_repository.dart';

class DemoSession implements SessionRepository {
  const DemoSession();
  @override
  AccessState get current => AccessState.localDemo;

  @override
  Stream<AccessState> get changes => const Stream.empty();
}

class SupabaseSession implements SessionRepository {
  SupabaseSession(this._auth);
  final GoTrueClient _auth;

  @override
  AccessState get current => _auth.currentSession == null
      ? AccessState.signedOut
      : AccessState.signedIn;

  @override
  Stream<AccessState> get changes => _auth.onAuthStateChange
      .map(
        (event) => event.session == null
            ? AccessState.signedOut
            : AccessState.signedIn,
      )
      .distinct();
}
