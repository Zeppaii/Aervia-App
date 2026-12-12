import 'dart:convert';
import 'dart:async';

import 'package:aervia/app/router/app_router.dart';
import 'package:aervia/app/router/entry_state.dart';
import 'package:aervia/core/design/fields.dart';
import 'package:aervia/core/services/travel_preferences.dart';
import 'package:aervia/features/booking/application/booking_controller.dart';
import 'package:aervia/features/booking/domain/booking_draft.dart';
import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/features/payment/domain/receipt.dart';
import 'package:aervia/features/profile/data/travel_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' as ui;

Map<String, dynamic> ticketFixture(
  String id,
  DateTime out, {
  bool cancelled = false,
}) {
  Map<String, dynamic> leg(String a, String b, DateTime depart, int n) {
    final arrive = depart.add(const Duration(minutes: 115));
    return {
      'flight': 'f$n',
      'origin': a,
      'destination': b,
      'number': n == 0 ? 'AV207' : 'AV208',
      'airline': 'Aervia Demo Air',
      'departUtc': depart.toIso8601String(),
      'arriveUtc': arrive.toIso8601String(),
      'depart': depart
          .add(Duration(hours: a == 'CGK' ? 7 : 8))
          .toIso8601String(),
      'arrive': arrive
          .add(Duration(hours: b == 'CGK' ? 7 : 8))
          .toIso8601String(),
      'originZone': a == 'CGK' ? 'Asia/Jakarta' : 'Asia/Makassar',
      'destinationZone': b == 'CGK' ? 'Asia/Jakarta' : 'Asia/Makassar',
      'minutes': 115,
      'stops': 0,
      'cabin': 'economy',
      'family': 'Flex',
      'benefits': ['Kabin 7 kg', 'Bagasi 15 kg'],
      'people': [
        {'name': 'Nadia Putri', 'seat': '4A', 'kg': 0},
        {'name': 'Raka Pratama', 'seat': '4B', 'kg': 10},
      ],
    };
  }

  return {
    'id': id,
    'reference': 'AV-L-${id.substring(0, 8).toUpperCase()}',
    'status': cancelled ? 'cancelled_demo' : 'confirmed',
    'confirmed': out.subtract(const Duration(days: 10)).toIso8601String(),
    'local': true,
    'total': 4560000,
    'method': 'qris',
    'price': {'base': 4000000, 'fees': 250000, 'seats': 160000, 'bags': 150000},
    'legs': [
      leg('CGK', 'DPS', out, 0),
      leg('DPS', 'CGK', out.add(const Duration(days: 2)), 1),
    ],
  };
}

class _DelayedCancellation extends LocalPayments {
  _DelayedCancellation(TravelPreferences prefs) : super(Future.value(prefs));
  final gate = Completer<void>();
  @override
  Future<BookingReceipt> cancel(
    String id,
    String reference,
    String requestId,
  ) async {
    await gate.future;
    return super.cancel(id, reference, requestId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FlightSelection selection;
  final day = shiftDay(travelDay(DateTime.now()), 2);
  setUpAll(() async {
    for (final (family, path) in [
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
    final f = (await DemoFlights().search((
      origin: 'CGK',
      destination: 'DPS',
      first: day,
      last: day,
      cabin: Cabin.economy,
    ))).first;
    selection = FlightSelection(
      SearchCriteria(
        origin: 'CGK',
        destination: 'DPS',
        departure: day,
        passengers: 1,
        cabin: Cabin.economy,
      ),
      f,
    );
  });
  Future<ProviderContainer> mount(
    WidgetTester t, {
    PaymentRepository Function(TravelPreferences)? payments,
  }) async {
    ui.viewport(t);
    final app = await ui.mount(t, payments: payments);
    await ui.tap(t, find.text('Masuk ke demo lokal'));
    await t.runAsync(
      () => app.read(flightRepositoryProvider).search((
        origin: 'CGK',
        destination: 'DPS',
        first: day,
        last: day,
        cabin: Cabin.economy,
      )),
    );
    return app;
  }

  test('category uses UTC across the whole trip and tolerates historical wall-clock receipts', () {
    final now = DateTime.utc(2030, 2, 1), j = ticketFixture(newDraftId(), now);
    final r = BookingReceipt.fromJson(j);
    expect(r.category(now.add(const Duration(days: 1))), TripCategory.upcoming);
    expect(r.activeLeg(now.add(const Duration(days: 1))).origin, 'DPS');
    expect(r.category(r.legs.last.arrivalUtc), TripCategory.completed);
    j['status'] = 'cancelled_demo';
    j.remove('price');
    for (final l in j['legs']) {
      l.remove('departUtc');
      l.remove('arriveUtc');
    }
    final old = BookingReceipt.fromJson(j);
    expect(old.price, isNull);
    expect(old.legs.first.departureUtc, now);
    expect(old.category(now), TripCategory.cancelled);
  });
  test('local cancellation replays once, preserves payment and releases only the future booking seats', () async {
    final now = DateTime.now().toUtc();
    final rows = <String, String>{};
    final upcoming = ticketFixture(
      newDraftId(),
      now.add(const Duration(days: 3)),
    );
    final one = ticketFixture(newDraftId(), now.add(const Duration(days: 3)));
    one['legs'].removeLast();
    one['legs'][0]['people'] = [
      {'name': 'Other traveller', 'seat': '5A', 'kg': 0},
    ];
    final started = ticketFixture(
      newDraftId(),
      now.subtract(const Duration(hours: 2)),
    );
    final completed = ticketFixture(
      newDraftId(),
      now.subtract(const Duration(days: 5)),
    );
    for (final raw in [upcoming, one, started, completed]) {
      if (raw == started || raw == completed) {
        for (final leg in raw['legs']) {
          leg['flight'] = 'historical';
        }
      }
      rows['${LocalPayments.prefix}${raw['id']}'] = jsonEncode({
        'receipt': raw,
        'attempts': {
          'original': {'success': true},
        },
      });
    }
    SharedPreferences.setMockInitialValues(rows);
    final prefs = TravelPreferences(await SharedPreferences.getInstance());
    LocalPayments reopen() => LocalPayments(Future.value(prefs));
    final repo = reopen();
    for (final raw in [started, completed]) {
      await expectLater(
        repo.cancel(raw['id'], raw['reference'], newDraftId()),
        throwsA(isA<CheckoutProblem>()),
      );
    }
    await expectLater(
      repo.cancel(upcoming['id'], 'wrong', newDraftId()),
      throwsA(isA<CheckoutProblem>()),
    );
    final key = newDraftId();
    final replies = await Future.wait([
      for (final client in [repo, reopen()])
        client.cancel(upcoming['id'], upcoming['reference'], key),
    ]);
    expect(replies.first.cancelledAt, isNotNull);
    expect(replies.last.cancelledAt, replies.first.cancelledAt);
    expect(repo.claimed(prefs, 'f0'), {'5A'});
    expect(repo.claimed(prefs, 'f1'), isEmpty);
    expect((await reopen().read(upcoming['id']))!.cancelled, isTrue);
    expect(
      jsonDecode(
        prefs.store.getString('${LocalPayments.prefix}${upcoming['id']}')!,
      )['attempts']['original']['success'],
      true,
    );
    await expectLater(
      repo.cancel(upcoming['id'], upcoming['reference'], newDraftId()),
      throwsA(isA<CheckoutProblem>()),
    );
    expect(
      (await repo.cancel(
        one['id'],
        one['reference'],
        newDraftId(),
      )).legs.length,
      1,
    );
    expect(repo.claimed(prefs, 'f0'), isEmpty);
  });
  for (final compact in [false, true]) {
    testWidgets(
      'confirm and reopen cancelled ticket at ${compact ? '320 dark 200%' : '390 light'}',
      (t) async {
        late _DelayedCancellation repo;
        final app = await mount(
              t,
              payments: (p) => repo = _DelayedCancellation(p),
            ),
            router = app.read(routerProvider);
        if (compact) {
          ui.viewport(t, const Size(320, 640));
          t.platformDispatcher.textScaleFactorTestValue = 2;
          t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        }
        final id = newDraftId(),
            raw = ticketFixture(
              id,
              DateTime.now().toUtc().add(const Duration(days: 4)),
            );
        await app
            .read(preferencesProvider)
            .store
            .setString(
              '${LocalPayments.prefix}$id',
              jsonEncode({'receipt': raw}),
            );
        router.go('/trips/$id');
        await t.pumpAndSettle();
        await ui.tap(t, find.text('Opsi pembatalan'));
        final mode = compact ? 'compact-dark' : 'light';
        await ui.capture(t, 'phase02-$mode-confirm');
        final store = app.read(preferencesProvider).store;
        final key = '${LocalPayments.prefix}$id';
        final saved = store.getString(key)!;
        await store.remove(key);
        await ui.tap(t, find.text('Konfirmasi pembatalan'));
        expect(find.text('Membatalkan…'), findsOneWidget);
        await ui.capture(t, 'phase02-$mode-loading');
        repo.gate.complete();
        await t.pumpAndSettle();
        expect(find.text('Pesanan tidak ditemukan.'), findsOneWidget);
        await ui.capture(t, 'phase02-$mode-error');
        await store.setString(key, saved);
        await ui.tap(t, find.text('Konfirmasi pembatalan'));
        expect(find.text('Perjalanan dibatalkan'), findsOneWidget);
        await ui.capture(t, 'phase02-$mode-success');
        await ui.tap(t, find.text('Lihat perjalanan dibatalkan'));
        expect(router.state.uri.queryParameters['category'], 'cancelled');
        await ui.tap(t, find.text('Lihat detail'));
        expect(find.text('Opsi pembatalan'), findsNothing);
        await ui.tap(t, find.text('Lihat e-ticket'));
        expect(find.text('E-TICKET DIBATALKAN'), findsOneWidget);
        await ui.capture(t, 'phase02-$mode-ticket');
      },
    );
  }
  test('local library survives repository recreation and saves a cabin option once', () async {
    SharedPreferences.setMockInitialValues({});
    final first = LocalLibrary(),
        item = SavedOption.fromFlight(selection.outbound),
        id = newDraftId();
    await Future.wait([
      first.saveOption(item, true),
      first.saveOption(item, true),
    ]);
    await first.rename('Nadia Putri');
    await first.putTraveller(
      id,
      Traveller(name: 'Nadia', birth: DateTime(1995)),
    );
    final reopened = LocalLibrary();
    expect((await reopened.saved()).single.key, item.key);
    expect((await reopened.profile()).name, 'Nadia Putri');
    await reopened.putTraveller(
      id,
      Traveller(name: 'Nadia Putri', birth: DateTime(1995)),
    );
    expect((await first.travellers()).single.person.name, 'Nadia Putri');
    await reopened.saveOption(item, false);
    await reopened.deleteTraveller(id);
    expect(await first.travellers(), isEmpty);
    expect(await first.saved(), isEmpty);
  });
  testWidgets(
    'multiple persisted bookings, category tabs, details and passenger-specific ticket',
    (t) async {
      final app = await mount(t),
          router = app.read(routerProvider),
          prefs = app.read(preferencesProvider);
      final now = DateTime.now().toUtc();
      for (final delta in [1, 4, -12]) {
        final id = newDraftId();
        await prefs.store.setString(
          '${LocalPayments.prefix}$id',
          jsonEncode({
            'receipt': ticketFixture(id, now.add(Duration(days: delta))),
          }),
        );
      }
      router.go('/trips');
      await t.pumpAndSettle();
      expect(find.text('Lihat detail'), findsNWidgets(2));
      router.go('/profile');
      await t.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await ui.capture(t, 'profile-with-trips');
      router.go('/trips');
      await t.pumpAndSettle();
      await ui.capture(t, 'trips-light');
      await ui.tap(t, find.text('Selesai'));
      expect(find.text('Lihat detail'), findsOneWidget);
      await ui.tap(t, find.text('Dibatalkan'));
      expect(find.text('Belum ada perjalanan dibatalkan'), findsOneWidget);
      await ui.tap(t, find.text('Mendatang'));
      await ui.tap(t, find.text('Lihat detail').first);
      await ui.capture(t, 'trip-details');
      await ui.tap(t, find.text('Opsi pembatalan'));
      await ui.capture(t, 'cancel-preview');
      expect(find.text('Konfirmasi pembatalan'), findsOneWidget);
      await ui.tap(t, find.text('Pertahankan perjalanan'));
      expect(find.text('Bukti pembayaran simulasi'), findsOneWidget);
      await ui.tap(t, find.text('Raka Pratama').last);
      expect(router.state.uri.queryParameters, {
        'segment': '1',
        'passenger': '1',
      });
      expect(find.textContaining('4B · Ekonomi'), findsOneWidget);
    },
  );
  testWidgets(
    'discovery handoff preserves search preferences; hearts revalidate and synchronize',
    (t) async {
      final app = await mount(t), router = app.read(routerProvider);
      final criteria = SearchCriteria(
        origin: 'CGK',
        destination: 'DPS',
        departure: day,
        passengers: 2,
        cabin: Cabin.business,
      );
      router.go(criteria.uri.replace(path: '/home').toString());
      await t.pumpAndSettle();
      final homeContext = t.element(find.text('Mau terbang ke mana?'));
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/destinations/jakarta.jpg'),
          homeContext,
        ),
      );
      router.go('/explore');
      await t.pumpAndSettle();
      await ui.capture(t, 'explore-light');
      await t.enterText(find.byType(TextField), 'Surabaya');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Surabaya').last);
      await ui.tap(t, find.text('Cari penerbangan ke sini'));
      expect(router.state.uri.queryParameters['exploreTo'], 'SUB');
      expect(find.text('SUB'), findsWidgets);
      await ui.tap(t, find.text('Cari penerbangan').first);
      expect(router.state.uri.queryParameters['pax'], '2');
      expect(router.state.uri.queryParameters['cabin'], 'business');
      router.go(selection.criteria.uri.toString());
      await t.pumpAndSettle();
      await ui.tap(t, find.byTooltip('Simpan penerbangan').first);
      expect(find.byTooltip('Hapus dari tersimpan'), findsOneWidget);
      router.go('/saved');
      await t.pumpAndSettle();
      await ui.capture(t, 'saved-flights');
      await ui.tap(t, find.text('Detail'));
      expect(find.text('Detail penerbangan'), findsOneWidget);
      await ui.tap(t, find.byTooltip('Hapus dari tersimpan').last);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Belum ada penerbangan tersimpan'), findsOneWidget);
    },
  );
  testWidgets(
    'profile, traveller autofill, independent edits, deletion and dark settings',
    (t) async {
      final app = await mount(t), router = app.read(routerProvider);
      router.go('/profile');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Informasi pribadi'));
      await ui.tap(t, find.text('Edit nama'));
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap'),
        'Nadia Putri',
      );
      await ui.tap(t, find.text('Simpan perubahan'));
      router.go('/profile');
      await t.pumpAndSettle();
      expect(find.text('Nadia Putri'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Nadia Putri'));
      await t.drag(find.byType(ListView).last, const Offset(0, 1000));
      await t.pumpAndSettle();
      await ui.capture(t, 'profile-light');
      await t.ensureVisible(find.text('Tentang Aervia'));
      await ui.capture(t, 'profile-support');
      await ui.tap(t, find.text('Penumpang tersimpan'));
      await ui.tap(t, find.text('Tambah penumpang'));
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap'),
        'Nadia Putri Maharani Kusumawardhani',
      );
      t.widget<DateSelector>(find.byType(DateSelector)).onChanged!(
        DateTime(1994, 8, 12),
      );
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Simpan perubahan'));
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await ui.capture(t, 'saved-travellers');
      final c = app.read(bookingProvider.notifier);
      await c.start(selection);
      c.move(BookingStep.passengers);
      router.go('/booking/passengers');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Gunakan profil tersimpan'));
      await ui.tap(t, find.text('Nadia Putri Maharani Kusumawardhani').last);
      expect(
        app.read(bookingProvider)!.people.first.birth,
        DateTime(1994, 8, 12),
      );
      c.changeName(0, 'Nama perjalanan');
      router.go('/profile/travellers');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Nadia Putri Maharani Kusumawardhani'));
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap'),
        'Nadia P.',
      );
      await ui.tap(t, find.text('Simpan perubahan'));
      await ui.tap(t, find.byTooltip('Hapus Nadia P.'));
      await ui.tap(t, find.text('Batal'));
      expect(find.text('Nadia P.'), findsOneWidget);
      await ui.tap(t, find.byTooltip('Hapus Nadia P.'));
      await ui.tap(t, find.text('Hapus'));
      expect(find.text('Belum ada penumpang tersimpan.'), findsOneWidget);
      router.go('/profile/settings');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Gelap'));
      expect(
        app.read(preferencesProvider).store.getString('aervia.appearance'),
        'dark',
      );
      t.view.physicalSize = const Size(320, 640);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.view.padding = const FakeViewPadding(top: 16, bottom: 12);
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await ui.capture(t, 'settings-dark');
      final reopened = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(app.read(preferencesProvider)),
        ],
      );
      addTearDown(reopened.dispose);
      expect(reopened.read(appearanceProvider), ThemeMode.dark);
      router.go('/profile/travellers');
      await t.pumpAndSettle();
      await ui.tap(t, find.text('Tambah penumpang'));
      t.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap'),
        'Nadia Putri Maharani Kusumawardhani',
      );
      await t.ensureVisible(find.text('Simpan perubahan'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
