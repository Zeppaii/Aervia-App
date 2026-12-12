import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aervia/app/app.dart';
import 'package:aervia/app/router/app_router.dart';
import 'package:aervia/app/router/entry_state.dart';
import 'package:aervia/core/config/app_environment.dart';
import 'package:aervia/core/design/fields.dart';
import 'package:aervia/core/services/travel_preferences.dart';
import 'package:aervia/features/auth/application/session_provider.dart';
import 'package:aervia/features/auth/data/session_sources.dart';
import 'package:aervia/features/auth/domain/session_repository.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/flight_search/presentation/flight_results.dart';
import 'package:aervia/features/splash/presentation/start_screen.dart';
import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _GoogleAccount extends TestAccount {
  int launches = 0;
  @override
  bool get googleAvailable => true;
  @override
  Future<void> startGoogle() async {
    launches++;
    throw const AccountFailure('Google tidak dapat dibuka.');
  }
}

class TestAccount implements AccountRepository {
  @override
  bool get googleAvailable => false;
  @override
  Future<void> startGoogle() async =>
      throw const AccountFailure('Google belum tersedia.');
  String? codeAddress;
  String? requestedName;
  @override
  Future<void> requestPhoneCode(
    String phone, {
    String? registrationName,
  }) async {
    codeAddress = phone;
    requestedName = registrationName;
  }

  @override
  Future<void> verifyPhoneCode(String phone, String token) async {
    if (phone != codeAddress || token != '123456') {
      throw const AccountFailure('Kode tidak sesuai.');
    }
    emit(AccessState.signedIn);
  }

  TestAccount([this.current = AccessState.signedOut]);
  @override
  AccessState current;
  final events = StreamController<AccessState>.broadcast();
  @override
  Stream<AccessState> get changes => events.stream;
  @override
  String get displayName => 'Rani Putri';
  @override
  String get userId => 'test-user';
  int logins = 0, registrations = 0, requests = 0;
  void emit(AccessState state) {
    current = state;
    events.add(state);
  }

  @override
  Future<void> signIn(String email, String password) async {
    logins++;
    if (password == 'incorrect') {
      throw const AccountFailure('Email atau kata sandi keliru.');
    }
    emit(AccessState.signedIn);
  }

  @override
  Future<bool> register(String name, String email, String password) async {
    registrations++;
    return true;
  }

  @override
  Future<void> requestReset(String email) async {
    requests++;
  }

  @override
  Future<void> changePassword(String password) async {
    emit(AccessState.signedIn);
  }

  @override
  Future<void> signOut() async {
    emit(AccessState.signedOut);
  }
}

const frame = ValueKey('app-frame');
Future<void> capture(WidgetTester t, String name) async {
  if (!const bool.fromEnvironment('AERVIA_CAPTURE_PRODUCT')) return;
  final captureContext = t.element(find.byKey(frame));
  await t.runAsync(
    () => Future.wait([
      for (final path in [
        'assets/destinations/bali-dawn.jpg',
        'assets/editorial/wing.jpg',
        'assets/editorial/airliner.webp',
        for (final code in [
          'CGK',
          'DPS',
          'SUB',
          'KNO',
          'YIA',
          'UPG',
          'BPN',
          'LOP',
        ])
          'assets/editorial/$code.jpg',
      ])
        precacheImage(AssetImage(path), captureContext),
    ]),
  );
  await t.pump();
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final path = File('build/product-review/$name.png');
      await path.parent.create(recursive: true);
      await path.writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void viewport(WidgetTester t, [Size size = const Size(390, 844)]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
}

Future<ProviderContainer> mount(
  WidgetTester t, {
  SessionRepository? auth,
  PaymentRepository Function(TravelPreferences)? payments,
  bool onboarded = true,
}) async {
  SharedPreferences.setMockInitialValues({'aervia.onboarded': onboarded});
  final prefs = TravelPreferences(await SharedPreferences.getInstance());
  final container = ProviderContainer(
    overrides: [
      sessionRepositoryProvider.overrideWithValue(auth ?? const DemoSession()),
      preferencesProvider.overrideWithValue(prefs),
      if (payments != null)
        paymentRepositoryProvider.overrideWithValue(payments(prefs)),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const RepaintBoundary(key: frame, child: AerviaApp()),
    ),
  );
  await t.pumpAndSettle();
  return container;
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (family, path) in [
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
  });
  testWidgets(
    'phone registration validates the number and requires a verified SMS challenge',
    (t) async {
      viewport(t);
      final auth = TestAccount();
      addTearDown(auth.events.close);
      await mount(t, auth: auth);
      await tap(t, find.text('Buat akun'));
      await tap(t, find.text('Nomor HP'));
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap'),
        'Nadia Putri',
      );
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nomor ponsel'),
        'abc',
      );
      await tap(t, find.text('Kirim kode SMS'));
      expect(auth.codeAddress, isNull);
      await capture(t, 'phone-entry');
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nomor ponsel'),
        '0812 3456 7890',
      );
      await tap(t, find.text('Kirim kode SMS'));
      expect(auth.codeAddress, '+6281234567890');
      expect(auth.requestedName, 'Nadia Putri');
      expect(auth.current, AccessState.signedOut);
      expect(find.textContaining('Kirim ulang dalam'), findsOneWidget);
      await t.pump(const Duration(seconds: 60));
      expect(find.text('Kirim ulang kode'), findsOneWidget);
      await tap(t, find.text('Kirim ulang kode'));
      expect(find.textContaining('Kirim ulang dalam'), findsOneWidget);
      await capture(t, 'phone-verification');
      await t.enterText(
        find.widgetWithText(TextFormField, 'Kode SMS'),
        '999999',
      );
      await tap(t, find.text('Verifikasi kode'));
      expect(find.text('Kode tidak sesuai.'), findsOneWidget);
      await t.enterText(
        find.widgetWithText(TextFormField, 'Kode SMS'),
        '123456',
      );
      await tap(t, find.text('Verifikasi kode'));
      expect(find.text('Mau terbang ke mana?'), findsOneWidget);
    },
  );
  testWidgets(
    'configured Google starts OAuth and keeps welcome on launch failure',
    (t) async {
      viewport(t);
      final auth = _GoogleAccount();
      addTearDown(auth.events.close);
      await mount(t, auth: auth);
      await tap(t, find.text('Lanjut dengan Google'));
      expect(auth.launches, 1);
      expect(find.text('Google tidak dapat dibuka.'), findsOneWidget);
      expect(auth.current, AccessState.signedOut);
    },
  );
  for (final size in [
    const Size(320, 640),
    const Size(360, 800),
    const Size(390, 844),
    const Size(430, 932),
    const Size(480, 960),
  ]) {
    testWidgets('welcome remains scrollable at ${size.width}', (t) async {
      viewport(t, size);
      if (size.width == 320) {
        t.platformDispatcher.textScaleFactorTestValue = 2;
        t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        t.view.padding = const FakeViewPadding(top: 24, bottom: 12);
        addTearDown(t.view.resetPadding);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      }
      await mount(t);
      await capture(t, 'welcome-${size.width.toInt()}');
      await tap(t, find.text('Lanjut dengan nomor HP'));
      expect(find.text('Masuk dengan nomor HP'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('reduced-motion splash routes without an artificial delay', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await mount(t);
    expect(find.text('Masuk ke demo lokal'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  test('configuration selects demo only for empty values', () {
    String unsignedTestKey(String role) {
      final payload = base64Url.encode(utf8.encode(jsonEncode({'role': role})));
      return 'header.${payload.replaceAll('=', '')}.sig';
    }

    expect(const AppEnvironment().mode, BackendMode.demo);
    expect(
      AppEnvironment(
        url: 'https://example.org',
        publishableKey: unsignedTestKey('anon'),
      ).mode,
      BackendMode.supabase,
    );
    expect(
      () => AppEnvironment(
        url: 'https://example.org',
        publishableKey: unsignedTestKey('service_role'),
      ).mode,
      throwsFormatException,
    );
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
  });
  testWidgets('partial configuration shows a recovery message', (t) async {
    await t.pumpWidget(
      const app.Bootstrap(
        environment: AppEnvironment(url: 'https://example.org'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Periksa konfigurasi'), findsOneWidget);
  });
  testWidgets(
    'production bootstrap starts with splash, completes three pages and remembers completion',
    (t) async {
      viewport(t);
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(
        const RepaintBoundary(key: frame, child: app.Bootstrap()),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byType(StartScreen), findsOneWidget);
      await capture(t, 'splash');
      await t.pump(const Duration(milliseconds: 550));
      await capture(t, 'splash-approach');
      await t.pumpAndSettle();
      expect(find.text('Temukan tujuan berikutnya'), findsOneWidget);
      await capture(t, 'onboarding');
      await tap(t, find.text('Lanjut'));
      expect(find.text('Pilih penerbanganmu'), findsOneWidget);
      await tap(t, find.text('Lanjut'));
      await tap(t, find.text('Mulai'));
      expect(find.text('Masuk ke demo lokal'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool('aervia.onboarded'),
        isTrue,
      );
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(const app.Bootstrap());
      await t.pumpAndSettle();
      expect(find.text('Masuk ke demo lokal'), findsOneWidget);
    },
  );
  testWidgets(
    'validates real login and registration, handles verification, recovery and session changes',
    (t) async {
      viewport(t);
      final auth = TestAccount();
      addTearDown(auth.events.close);
      final container = await mount(t, auth: auth);
      final router = container.read(routerProvider);
      router.go('/trips');
      await t.pumpAndSettle();
      await capture(t, 'welcome');
      await tap(t, find.text('Google · Belum tersedia'));
      await capture(t, 'google-entry');
      await tap(t, find.text('Kembali ke pilihan masuk'));
      await tap(t, find.text('Lanjut dengan email'));
      await capture(t, 'login');
      await tap(t, find.text('Masuk'));
      expect(auth.logins, 0);
      expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
      await tap(t, find.text('Buat akun'));
      await capture(t, 'registration');
      final fields = find.byType(TextFormField);
      await t.enterText(fields.at(0), 'Rani Putri');
      await t.enterText(fields.at(1), 'rani@example.test');
      await t.enterText(fields.at(2), 'abcdefgh');
      await t.enterText(fields.at(3), 'wrong');
      await tap(t, find.text('Daftar'));
      expect(auth.registrations, 0);
      expect(find.text('Kata sandi belum cocok.'), findsOneWidget);
      await t.enterText(fields.at(3), 'abcdefgh');
      await tap(t, find.text('Daftar'));
      expect(auth.registrations, 1);
      await capture(t, 'email-verification');
      expect(find.textContaining('mengonfirmasi pendaftaran'), findsOneWidget);
      await tap(t, find.text('Kembali masuk'));
      if (find.text('Lanjut dengan email').evaluate().isNotEmpty) {
        await tap(t, find.text('Lanjut dengan email'));
      }
      await tap(t, find.text('Lupa kata sandi?').last);
      await capture(t, 'recovery');
      await t.enterText(fields.first, 'rani@example.test');
      await tap(t, find.text('Kirim tautan'));
      expect(auth.requests, 1);
      auth.emit(AccessState.passwordRecovery);
      await t.pumpAndSettle();
      await t.enterText(fields.at(0), 'abcdefgh');
      await t.enterText(fields.at(1), 'abcdefgh');
      await tap(t, find.text('Simpan kata sandi'));
      expect(find.text('Halo, Rani'), findsOneWidget);
      auth.emit(AccessState.signedOut);
      await t.pumpAndSettle();
      expect(find.text('Selamat datang'), findsOneWidget);
      await tap(t, find.text('Lanjut dengan email'));
      await t.enterText(fields.at(0), 'rani@example.test');
      await t.enterText(fields.at(1), 'incorrect');
      await tap(t, find.text('Masuk'));
      expect(find.text('Email atau kata sandi keliru.'), findsOneWidget);
      await t.enterText(fields.at(1), 'abcdefgh');
      await tap(t, find.text('Masuk'));
      expect(find.text('Halo, Rani'), findsOneWidget);
    },
  );
  testWidgets(
    'offline search preserves dates, route, passengers, cabin and recent searches across tabs',
    (t) async {
      viewport(t);
      final container = await mount(t, onboarded: false);
      await tap(t, find.text('Lewati'));
      final router = container.read(routerProvider);
      router.go('/search/results');
      await t.pumpAndSettle();
      expect(find.text('Masuk ke demo lokal'), findsOneWidget);
      await tap(t, find.text('Masuk ke demo lokal'));
      await capture(t, 'home-light');
      await t.ensureVisible(find.text('Jelajahi destinasi'));
      await t.drag(
        find.byKey(const PageStorageKey('home-feed')),
        const Offset(0, -400),
      );
      await t.pumpAndSettle();
      await capture(t, 'home-destination');
      await t.drag(
        find.byKey(const PageStorageKey('home-feed')),
        const Offset(0, 1200),
      );
      await t.pumpAndSettle();
      await tap(t, find.byType(DateSelector).first);
      await capture(t, 'calendar');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, find.text('Cari penerbangan'));
      expect(find.text('Pilih tanggal keberangkatan.'), findsOneWidget);
      await tap(t, find.byTooltip('Tukar bandara'));
      await tap(t, find.text('Pulang pergi'));
      final now = DateTime.now(),
          depart = travelDay(now.add(const Duration(days: 3))),
          back = travelDay(now.add(const Duration(days: 7)));
      t.widget<DateSelector>(find.byType(DateSelector).first).onChanged!(
        depart,
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Cari penerbangan'));
      expect(find.text('Pilih tanggal pulang.'), findsOneWidget);
      t.widget<DateSelector>(find.byType(DateSelector).last).onChanged!(back);
      await t.pumpAndSettle();
      await tap(t, find.byType(PassengerSelector));
      await capture(t, 'passenger-selector');
      await tap(t, find.byTooltip('Tambah penumpang'));
      await tap(t, find.text('Terapkan'));
      await tap(t, find.text('Ekonomi'));
      await tap(t, find.text('Bisnis'));
      await tap(t, find.text('Cari penerbangan'));
      final result = t
          .widget<FlightResults>(find.byType(FlightResults))
          .criteria!;
      expect(
        [
          result.origin,
          result.destination,
          result.departure,
          result.returnDate,
          result.passengers,
          result.cabin,
        ],
        ['DPS', 'CGK', depart, back, 2, Cabin.business],
      );
      final revised = DateTime(depart.year, depart.month, depart.day + 1);
      await tap(t, find.text('${revised.day}').first);
      await t.drag(
        find.descendant(
          of: find.byType(FlightResults),
          matching: find.byType(ListView),
        ),
        const Offset(0, 800),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('Ubah pencarian'));
      expect(
        t.widget<DateSelector>(find.byType(DateSelector).first).value,
        revised,
      );
      expect(
        t.widget<DateSelector>(find.byType(DateSelector).last).value,
        back,
      );
      expect(find.text('Pencarian terakhir'), findsOneWidget);
      await tap(t, find.text('Jelajah'));
      expect(find.text('Temukan destinasi'), findsOneWidget);
      await tap(t, find.text('Perjalanan').last);
      expect(find.text('Itinerari perjalanan'), findsOneWidget);
      await tap(t, find.text('Simpan'));
      expect(find.text('Penerbangan tersimpan'), findsOneWidget);
      await tap(t, find.text('Profil').last);
      await tap(t, find.text('Keluar dari demo'));
      expect(find.text('Masuk ke demo lokal'), findsOneWidget);
    },
  );
  test('criteria reject duplicate airports, stale dates, invalid cabin, passenger count and malformed dates', () {
    final today = DateTime(2027, 1, 1);
    final q = SearchCriteria(
      origin: 'CGK',
      destination: 'DPS',
      departure: today,
      passengers: 1,
      cabin: Cabin.economy,
    ).uri;
    for (final fields in [
      {'to': 'CGK'},
      {'depart': '2026-01-01'},
      {'depart': '2027-02-30'},
      {'return': '2026-12-31'},
      {'pax': '10'},
      {'cabin': 'bad'},
    ]) {
      expect(
        SearchCriteria.fromUri(
          q.replace(queryParameters: {...q.queryParameters, ...fields}),
          today: today,
        ),
        isNull,
      );
    }
    expect(SearchCriteria.fromUri(q, today: today)?.uri, q);
  });
  testWidgets(
    'restored account opens home; compact dark UI remains usable with keyboard and text scaling',
    (t) async {
      viewport(t, const Size(320, 640));
      t.view.padding = const FakeViewPadding(top: 20, bottom: 12);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      final auth = TestAccount(AccessState.signedIn);
      addTearDown(auth.events.close);
      await mount(t, auth: auth);
      expect(find.text('Halo, Rani'), findsOneWidget);
      await capture(t, 'home-compact-dark');
      await tap(t, find.text('CGK').first);
      expect(find.text('Bandara asal'), findsOneWidget);
      t.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(find.byType(TextFormField), 'zzz');
      await t.pumpAndSettle();
      expect(find.text('Bandara tidak ditemukan'), findsOneWidget);
      await capture(t, 'airport-keyboard-compact');
      expect(t.takeException(), isNull);
      t.view.resetViewInsets();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, find.text('Cari penerbangan'));
      expect(find.text('Pilih tanggal keberangkatan.'), findsOneWidget);
    },
  );
}
