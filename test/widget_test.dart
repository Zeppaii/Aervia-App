import 'dart:async';

import 'package:aervia/app/app.dart';
import 'package:aervia/app/router/app_router.dart';
import 'package:aervia/core/config/app_environment.dart';
import 'package:aervia/features/auth/application/session_provider.dart';
import 'package:aervia/features/auth/domain/session_repository.dart';
import 'package:aervia/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TestSession implements SessionRepository {
  final events = StreamController<AccessState>.broadcast();
  @override
  AccessState get current => AccessState.signedOut;
  @override
  Stream<AccessState> get changes => events.stream;
}

void main() {
  test(
    'empty configuration selects demo and incomplete configuration fails',
    () {
      expect(const AppEnvironment().mode, BackendMode.demo);
      expect(
        () => const AppEnvironment(url: 'https://example.org').mode,
        throwsFormatException,
      );
      expect(
        () => const AppEnvironment(
          url: 'https://example.org',
          publishableKey: 'sb_secret_example',
        ).mode,
        throwsFormatException,
      );
      expect(
        const AppEnvironment(
          url: 'https://example.org',
          publishableKey: 'sb_publishable_example',
        ).mode,
        BackendMode.supabase,
      );
    },
  );

  testWidgets('production entry opens the offline catalogue and returns', (
    tester,
  ) async {
    app.main();
    await tester.pumpAndSettle();
    expect(find.text('Demo lokal'), findsOneWidget);
    await tester.tap(find.text('Lihat bandara'));
    await tester.pumpAndSettle();
    expect(find.text('CGK'), findsOneWidget);
    expect(find.text('DPS'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Aervia'), findsOneWidget);
  });

  testWidgets('partial configuration displays a configuration error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const app.Bootstrap(
        environment: AppEnvironment(url: 'https://example.org'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Periksa konfigurasi'), findsOneWidget);
    expect(find.text('Demo lokal'), findsNothing);
  });

  testWidgets(
    'guard rejects direct entry and responds to sign-in and sign-out',
    (tester) async {
      final session = TestSession();
      final container = ProviderContainer(
        overrides: [sessionRepositoryProvider.overrideWithValue(session)],
      );
      addTearDown(container.dispose);
      addTearDown(session.events.close);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AerviaApp(),
        ),
      );
      container.read(routerProvider).go('/airports');
      await tester.pumpAndSettle();
      expect(find.textContaining('Belum masuk'), findsOneWidget);
      session.events.add(AccessState.signedIn);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Bandara demo'), findsOneWidget);
      session.events.add(AccessState.signedOut);
      await tester.pumpAndSettle();
      expect(find.textContaining('Belum masuk'), findsOneWidget);
    },
  );
}
