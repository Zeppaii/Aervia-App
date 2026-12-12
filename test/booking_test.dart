import 'package:aervia/app/theme/aervia_theme.dart';
import 'package:aervia/app/router/app_router.dart';
import 'package:aervia/core/design/fields.dart';
import 'package:aervia/features/booking/application/booking_controller.dart';
import 'package:aervia/features/booking/domain/booking_draft.dart';
import 'package:aervia/features/booking/presentation/booking_screen.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' as shared;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ScheduledFlight first, second, back;
  late SearchCriteria criteria;
  late FlightSelection selection;
  setUpAll(() async {
    final repo = DemoFlights();
    final day = shiftDay(travelDay(DateTime.now()), 2);
    final outbound = await repo.search((
      origin: 'CGK',
      destination: 'DPS',
      first: day,
      last: day,
      cabin: Cabin.economy,
    ));
    first = outbound.first;
    second = outbound.last;
    final ret = shiftDay(day, 2);
    back = (await repo.search((
      origin: 'DPS',
      destination: 'CGK',
      first: ret,
      last: ret,
      cabin: Cabin.economy,
    ))).first;
    criteria = SearchCriteria(
      origin: 'CGK',
      destination: 'DPS',
      departure: day,
      returnDate: ret,
      passengers: 2,
      cabin: Cabin.economy,
    );
    selection = FlightSelection(criteria, first, back);
    for (final (family, path) in [
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
  });
  Future<ProviderContainer> open() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(bookingProvider.notifier).start(selection);
    return container;
  }

  void people(BookingController c) {
    c.person(0, Traveller(name: 'Nadia Putri', birth: DateTime(1994, 8, 12)));
    c.person(1, Traveller(name: 'Raka Pratama', birth: DateTime(2013, 5, 1)));
    c.contact(email: 'traveller@example.test', phone: '+62 812 3456 789');
  }

  test('round trip draft validates passengers and reconciles only dependent inventory', () async {
    final container = await open();
    final c = container.read(bookingProvider.notifier);
    BookingDraft d() => container.read(bookingProvider)!;
    final id = d().id;
    expect(c.move(BookingStep.seats), isFalse);
    expect(c.move(BookingStep.passengers), isTrue);
    expect(c.move(BookingStep.seats), isFalse);
    people(c);
    expect(c.move(BookingStep.seats), isTrue);
    expect(c.seat(0, 1, '6A'), isFalse);
    expect(c.seat(0, 1, '7C'), isFalse);
    expect(c.seat(0, 1, '4A'), isTrue);
    expect(c.seat(0, 2, '4A'), isFalse);
    expect(c.seat(1, 2, '4A'), isTrue);
    expect(c.seat(0, 2, '8F'), isTrue);
    expect(c.seat(0, 2, '8F'), isTrue);
    expect(d().legs.first.seats.containsKey(2), isFalse);
    c.fare(0, first.fares.last.id);
    expect(d().legs.first.seats[1]?.number, '4A');
    c.bag(1, 2, d().legs.last.inventory.bags.last.id);
    expect(d().price.seats, 160000);
    expect(d().price.bags, 250000);
    expect(d().price.fees, 65000 * 4);
    expect(
      d().price.total,
      (first.fares.last.total + back.fares.first.total) * 2 + 410000,
    );
    c.bag(1, 2, null);
    expect(d().price.bags, 0);
    expect(c.move(BookingStep.baggage), isTrue);
    expect(await c.review(), isTrue);
    expect(d().submission['p_id'], id);
    expect(d().submission['p_phone'], '+628123456789');
    await c.start(FlightSelection(criteria, second, back));
    expect(d().id, id);
    expect(d().passengers.last.name, 'Raka Pratama');
    expect(d().legs.first.seats, isEmpty);
    expect(d().legs.last.seats[2]?.number, '4A');
  });
  test(
    'one-way review accepts skipped seats and baggage and counts fares once',
    () async {
      final container = await open();
      final c = container.read(bookingProvider.notifier);
      final one = SearchCriteria(
        origin: first.origin,
        destination: first.destination,
        departure: criteria.departure,
        passengers: 1,
        cabin: Cabin.economy,
      );
      await c.start(FlightSelection(one, first));
      c.person(0, Traveller(name: 'Aria', birth: DateTime(1990)));
      c.contact(email: 'a@example.test', phone: '08123456789');
      expect(await c.review(), isFalse);
      for (final step in [
        BookingStep.passengers,
        BookingStep.seats,
        BookingStep.baggage,
      ]) {
        expect(c.move(step), isTrue);
      }
      expect(await c.review(), isTrue);
      final d = container.read(bookingProvider)!;
      expect(d.price.total, first.price);
      expect(d.legs.single.seats, isEmpty);
      expect(d.legs.single.bags, isEmpty);
    },
  );
  testWidgets(
    'results to booking through production router, guarded steps and preserved back navigation',
    (t) async {
      shared.viewport(t);
      final container = await shared.mount(t);
      await shared.tap(t, find.text('Masuk ke demo lokal'));
      final router = container.read(routerProvider);
      router.go('/booking/review');
      await t.pumpAndSettle();
      expect(find.text('Pilih penerbangan dahulu'), findsOneWidget);
      await t.runAsync(
        () => container.read(flightRepositoryProvider).search((
          origin: 'CGK',
          destination: 'DPS',
          first: criteria.departure,
          last: criteria.departure,
          cabin: Cabin.economy,
        )),
      );
      router.go(criteria.uri.toString());
      await t.pumpAndSettle();
      await shared.tap(t, find.text('Pilih').first);
      await shared.tap(t, find.text('Pilih').first);
      await shared.tap(t, find.text('Pilih tarif'));
      expect(find.text('Tarif per penumpang'), findsOneWidget);
      router.go('/booking/review');
      await t.pumpAndSettle();
      expect(router.state.uri.path, '/booking/fare');
      await shared.tap(t, find.text('Lanjut'));
      expect(router.state.uri.path, '/booking/passengers');
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap sesuai identitas'),
        'Nadia Putri',
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(router.state.uri.path, '/booking/fare');
      await shared.tap(t, find.text('Lanjut'));
      expect(find.text('Nadia Putri'), findsWidgets);
    },
  );
  Future<void> render(
    WidgetTester t,
    ProviderContainer container, {
    bool compact = false,
  }) async {
    shared.viewport(t, compact ? const Size(320, 640) : const Size(390, 844));
    if (compact) {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      t.view.padding = const FakeViewPadding(top: 18, bottom: 12);
      addTearDown(t.view.resetPadding);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: shared.frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('id'),
            supportedLocales: const [Locale('id')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: compact ? Aviation.darkTheme : Aviation.theme,
            home: const BookingScreen(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'five screens render and the cabin supports segment and passenger assignments',
    (t) async {
      final container = await open();
      await render(t, container);
      await shared.capture(t, 'booking-fare');
      await shared.tap(t, find.text('Flex'));
      await shared.tap(t, find.text('Lanjut'));
      await shared.tap(t, find.text('Lanjut'));
      expect(find.text('Masukkan nama lengkap.'), findsOneWidget);
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap sesuai identitas'),
        'Nadia Putri',
      );
      t.widget<DateSelector>(find.byType(DateSelector)).onChanged!(
        DateTime(1994, 8, 12),
      );
      await t.pumpAndSettle();
      expect(container.read(bookingProvider)!.people.first.name, 'Nadia Putri');
      await shared.tap(t, find.text('Penumpang 2'));
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nama lengkap sesuai identitas'),
        'Raka Pratama',
      );
      t.widget<DateSelector>(find.byType(DateSelector)).onChanged!(
        DateTime(2013, 5, 1),
      );
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextFormField, 'Email kontak'),
        'traveller@example.test',
      );
      await t.enterText(
        find.widgetWithText(TextFormField, 'Nomor telepon'),
        '+62 812 3456 789',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await shared.tap(t, find.text('Nadia Putri'));
      await t.drag(find.byType(ListView), const Offset(0, 800));
      await t.pumpAndSettle();
      await shared.capture(t, 'booking-passengers');
      await shared.tap(t, find.text('Lanjut'));
      await shared.capture(t, 'booking-seats-overview');
      final seat = find.byKey(const ValueKey('seat-4A'));
      await shared.tap(t, seat);
      await t.ensureVisible(find.byIcon(Icons.keyboard_double_arrow_up));
      await t.drag(find.byType(ListView), const Offset(0, 45));
      await t.pumpAndSettle();
      await shared.capture(t, 'booking-seats');
      expect(
        container.read(bookingProvider)!.legs.first.seats[1]?.number,
        '4A',
      );
      await shared.tap(t, find.text('Pulang'));
      await shared.tap(t, find.text('P2'));
      await shared.tap(t, find.byKey(const ValueKey('seat-19F')));
      expect(
        container.read(bookingProvider)!.legs.last.seats[2]?.number,
        '19F',
      );
      await shared.tap(t, find.text('Lanjut'));
      await shared.tap(t, find.text('Tambah 10 kg'));
      await shared.capture(t, 'booking-baggage');
      await shared.tap(t, find.text('Tinjau draf'));
      expect(find.text('Perjalanan Anda'), findsOneWidget);
      await shared.capture(t, 'booking-review');
      await t.ensureVisible(find.text('Pajak & biaya'));
      await t.pumpAndSettle();
      await shared.capture(t, 'booking-review-price');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'compact dark cabin scrolls at 200 percent, sticky controls, long names, keyboard and reduced motion',
    (t) async {
      final container = await open();
      final c = container.read(bookingProvider.notifier);
      people(c);
      c.person(
        0,
        Traveller(
          name: 'Nadia Putri Maharani Kusumawardhani',
          birth: DateTime(1994, 8, 12),
        ),
      );
      c.move(BookingStep.passengers);
      await render(t, container, compact: true);
      final email = find.widgetWithText(TextFormField, 'Email kontak');
      await t.ensureVisible(email);
      await t.enterText(email, 'nadia@example.test');
      t.view.viewInsets = const FakeViewPadding(bottom: 200);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      await t.ensureVisible(email);
      await shared.capture(t, 'booking-passenger-keyboard');
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await shared.tap(t, find.text('Lanjut'));
      await shared.tap(t, find.byKey(const ValueKey('seat-19F')));
      await shared.capture(t, 'booking-seats-compact-dark');
      expect(find.text('P1 · 19F'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
