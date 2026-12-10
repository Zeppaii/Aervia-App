import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../features/auth/application/session_provider.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../features/home/presentation/airports_screen.dart';
import '../../features/splash/presentation/start_screen.dart';

class _RouteSession extends ChangeNotifier {
  _RouteSession(SessionRepository repository) : access = repository.current {
    _subscription = repository.changes.listen(
      (next) {
        access = next;
        failed = false;
        notifyListeners();
      },
      onError: (Object error) {
        access = AccessState.signedOut;
        failed = true;
        notifyListeners();
      },
    );
  }
  AccessState access;
  bool failed = false;
  late final StreamSubscription<AccessState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final session = _RouteSession(ref.watch(sessionRepositoryProvider));
  final router = GoRouter(
    refreshListenable: session,
    redirect: (_, state) =>
        state.uri.path == '/airports' && session.access == AccessState.signedOut
        ? '/'
        : null,
    routes: [
      GoRoute(
        path: '/',
        name: 'start',
        builder: (_, _) => ListenableBuilder(
          listenable: session,
          builder: (_, _) =>
              StartScreen(access: session.access, sessionError: session.failed),
        ),
        routes: [
          GoRoute(
            path: 'airports',
            name: 'airports',
            builder: (_, _) => const AirportsScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});
