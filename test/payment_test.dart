import 'dart:async';

import 'package:aervia/app/router/app_router.dart';

import 'package:aervia/app/theme/aervia_theme.dart';
import 'package:aervia/core/services/travel_preferences.dart';
import 'package:aervia/features/booking/application/booking_controller.dart';
import 'package:aervia/features/booking/domain/booking_draft.dart';
import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/features/payment/domain/receipt.dart';
import 'package:aervia/features/payment/presentation/payment_screen.dart';
import 'package:aervia/features/payment/presentation/ticket_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' as shared;

class ControlledPayments implements PaymentRepository {
  @override
  Future<TripHistory> history() => local.history();
  @override
  Future<BookingReceipt> cancel(String id, String reference, String key) =>
      local.cancel(id, reference, key);
  ControlledPayments(this.local);
  final LocalPayments local;
  final requests = <PaymentRequest>[];
  Completer<void> gate = Completer<void>();
  bool loseResponse = false;
  @override
  Future<BookingReceipt?> submit(BookingDraft d, PaymentRequest r) async {
    requests.add(r);
    await gate.future;
    final result = await local.submit(d, (
      key: r.key,
      method: r.method,
      simulateSuccess: requests.length > 1 || loseResponse,
    ));
    if (loseResponse) {
      loseResponse = false;
      throw TimeoutException('test response');
    }
    return result;
  }

  @override
  Future<BookingReceipt?> read(String id) => local.read(id);
  @override
  Future<String?> latest() => local.latest();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FlightSelection trip;
  late TravelPreferences prefs;
  late LocalPayments local;
  late ControlledPayments simulator;
  late ProviderContainer scope;
  late BookingDraft draft;
  setUpAll(() async {
    for (final (family, path) in [
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(path))).load();
    }
    final day = shiftDay(travelDay(DateTime.now()), 2), ret = shiftDay(day, 2);
    final flights = DemoFlights();
    Future<ScheduledFlight> findFlight(String a, String b, DateTime d) async =>
        (await flights.search((
          origin: a,
          destination: b,
          first: d,
          last: d,
          cabin: Cabin.economy,
        ))).first;
    trip = FlightSelection(
      SearchCriteria(
        origin: 'CGK',
        destination: 'DPS',
        departure: day,
        returnDate: ret,
        passengers: 2,
        cabin: Cabin.economy,
      ),
      await findFlight('CGK', 'DPS', day),
      await findFlight('DPS', 'CGK', ret),
    );
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = TravelPreferences(await SharedPreferences.getInstance());
    local = LocalPayments(Future.value(prefs));
    simulator = ControlledPayments(local);
    scope = ProviderContainer(
      overrides: [paymentRepositoryProvider.overrideWithValue(simulator)],
    );
    final c = scope.read(bookingProvider.notifier);
    await c.start(trip);
    c.person(0, Traveller(name: 'Nadia Putri', birth: DateTime(1994, 8, 12)));
    c.person(1, Traveller(name: 'Raka Pratama', birth: DateTime(2013, 5, 1)));
    c.contact(email: 'qa@example.test', phone: '+628123456789');
    c.move(BookingStep.passengers);
    c.move(BookingStep.seats);
    c.seat(0, 1, '4A');
    c.seat(1, 2, '19F');
    c.bag(1, 2, scope.read(bookingProvider)!.legs.last.inventory.bags.first.id);
    c.move(BookingStep.baggage);
    expect(await c.review(), true);
    draft = scope.read(bookingProvider)!;
  });
  tearDown(() => scope.dispose());
  testWidgets(
    'one-way review confirms through the application router and reopens from Perjalanan',
    (t) async {
      shared.viewport(t);
      final app = await shared.mount(t);
      await shared.tap(t, find.text('Masuk ke demo lokal'));
      final router = app.read(routerProvider),
          c = app.read(bookingProvider.notifier);
      router.go('/checkout');
      await t.pumpAndSettle();
      expect(router.state.uri.path, '/home');
      final outbound = trip.outbound;
      await c.start(
        FlightSelection(
          SearchCriteria(
            origin: outbound.origin,
            destination: outbound.destination,
            departure: trip.criteria.departure,
            passengers: 1,
            cabin: outbound.cabin,
          ),
          outbound,
        ),
      );
      c.person(0, draft.people.first);
      c.contact(email: draft.email, phone: draft.phone);
      c.move(BookingStep.passengers);
      c.move(BookingStep.seats);
      c.move(BookingStep.baggage);
      expect(await c.review(), true);
      final id = app.read(bookingProvider)!.id;
      router.go('/booking/review');
      await t.pumpAndSettle();
      await shared.tap(t, find.text('Pilih pembayaran'));
      expect(router.state.uri.path, '/checkout');
      await shared.tap(t, find.text('Virtual Account'));
      await shared.tap(t, find.text('Mulai simulasi'));
      expect(router.state.uri.path, '/confirmation/$id');
      expect(app.read(bookingProvider), isNull);
      await shared.tap(t, find.text('Lihat e-ticket'));
      expect(router.state.uri.path, '/ticket/$id');
      await shared.tap(t, find.text('Kembali ke beranda'));
      router.go('/trips');
      await t.pumpAndSettle();
      await shared.tap(t, find.text('Lihat detail'));
      expect(router.state.uri.path, '/trips/$id');
      expect(t.takeException(), isNull);
    },
  );
  PaymentRequest request(bool ok) =>
      (key: newDraftId(), method: PaymentMethod.wallet, simulateSuccess: ok);
  BookingDraft another(List<BookingLeg> legs) => BookingDraft(
    id: newDraftId(),
    selection: trip,
    legs: legs,
    people: draft.people,
    email: draft.email,
    phone: draft.phone,
    step: BookingStep.review,
  );
  void bindWidgetClock() {
    local = LocalPayments(Future.value(prefs));
    simulator = ControlledPayments(local);
    scope.updateOverrides([
      paymentRepositoryProvider.overrideWithValue(simulator),
    ]);
  }

  test('demo persists one complete receipt, replays failures and successes, and rejects conflicting seats', () async {
    final failed = request(false);
    expect(await local.submit(draft, failed), null);
    expect(await local.submit(draft, failed), null);
    expect(await local.read(draft.id), null);
    expect(local.claimed(prefs, trip.outbound.id), isEmpty);
    final success = request(true);
    final tickets = await Future.wait([
      local.submit(draft, success),
      local.submit(draft, success),
    ]);
    expect(tickets.first!.reference, tickets.last!.reference);
    final reopened = LocalPayments(
      Future.value(TravelPreferences(await SharedPreferences.getInstance())),
    );
    final r = (await reopened.read(draft.id))!;
    expect(r.local, true);
    expect(r.total, draft.price.total);
    expect(r.legs.length, 2);
    expect(r.legs.first.people.first.seat, '4A');
    expect(r.legs.last.people.last, (
      name: 'Raka Pratama',
      seat: '19F',
      kg: 10,
    ));
    expect(r.shareText, contains('DEMO BOOKING'));
    expect(r.shareText, isNot(contains(draft.email)));
    await expectLater(
      local.submit(draft, request(true)),
      throwsA(isA<CheckoutProblem>()),
    );
    await expectLater(
      local.submit(another(draft.legs), request(true)),
      throwsA(isA<CheckoutProblem>()),
    );
    final next = another([for (final l in draft.legs) l.copy(seats: {})]);
    final other = await local.submit(next, request(true));
    expect(other!.reference, isNot(r.reference));
    expect(await reopened.latest(), next.id);
    await expectLater(
      local.submit(next.copy(step: BookingStep.fare), request(true)),
      throwsA(isA<CheckoutProblem>()),
    );
  });
  Future<void> render(
    WidgetTester t,
    Widget screen, {
    bool dark = false,
  }) async {
    shared.viewport(t, dark ? const Size(320, 640) : const Size(390, 844));
    if (dark) {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: RepaintBoundary(
          key: shared.frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('id'),
            supportedLocales: const [Locale('id')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: dark ? Aviation.darkTheme : Aviation.theme,
            home: screen,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'payment selection, processing, recoverable failure, retry, confirmed ticket and share',
    (t) async {
      bindWidgetClock();
      await render(t, const PaymentScreen());
      await shared.tap(t, find.text('E-wallet'));
      await shared.capture(t, 'payment-method');
      await shared.tap(t, find.text('Mulai simulasi'));
      expect(simulator.requests.length, 1);
      await shared.capture(t, 'payment-processing');
      expect(find.text('Memproses pemesanan'), findsOneWidget);
      simulator.gate.complete();
      await t.pumpAndSettle();
      await shared.capture(t, 'payment-failed');
      expect(find.text('Simulasi belum berhasil'), findsOneWidget);
      await shared.tap(t, find.text('Ganti metode'));
      await shared.tap(t, find.text('QRIS'));
      await shared.tap(t, find.text('Mulai simulasi'));
      expect(simulator.requests.last.key, isNot(simulator.requests.first.key));
      expect(find.text('Pemesanan terkonfirmasi'), findsOneWidget);
      await shared.capture(t, 'payment-confirmation');
      await shared.tap(t, find.text('Lihat e-ticket'));
      expect(find.text('Jakarta'), findsOneWidget);
      expect(find.text('Denpasar'), findsOneWidget);
      await shared.capture(t, 'payment-ticket');
      await shared.tap(t, find.text('Pulang'));
      await shared.tap(t, find.byType(DropdownButtonFormField<int>));
      await shared.tap(t, find.text('Raka Pratama').last);
      expect(find.textContaining('19F'), findsWidgets);
      await t.ensureVisible(find.text('Bagikan itinerari'));
      await t.pumpAndSettle();
      await shared.capture(t, 'payment-ticket-stub');
      String? sharedText;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('dev.aervia/itinerary');
      messenger.setMockMethodCallHandler(channel, (call) async {
        sharedText = call.arguments as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await shared.tap(t, find.text('Bagikan itinerari'));
      expect(sharedText, contains('DPS → CGK'));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'checkout can close while a payment commits and the receipt reopens once',
    (t) async {
      bindWidgetClock();
      simulator.loseResponse = true;
      await render(t, const PaymentScreen());
      await shared.tap(t, find.text('QRIS'));
      await shared.tap(t, find.text('Mulai simulasi'));
      expect(simulator.requests, hasLength(1));
      await t.pumpWidget(const SizedBox());
      simulator.gate.complete();
      await t.pumpAndSettle();
      expect((await local.history()).trips, hasLength(1));
      await render(t, TicketScreen(id: draft.id, digital: true));
      expect(find.text('E-ticket digital'), findsOneWidget);
      expect(simulator.requests, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'lost success response recovers persisted booking without resubmitting',
    (t) async {
      bindWidgetClock();
      simulator.loseResponse = true;
      simulator.gate.complete();
      await render(t, const PaymentScreen());
      await shared.tap(t, find.text('QRIS'));
      await shared.tap(t, find.text('Mulai simulasi'));
      await shared.tap(t, find.text('Periksa status'));
      expect(find.text('Pemesanan terkonfirmasi'), findsOneWidget);
      expect(simulator.requests.length, 1);
    },
  );
  testWidgets(
    'reopens dark ticket by identifier with reduced motion and enlarged text',
    (t) async {
      bindWidgetClock();
      await local.submit(draft, request(true));
      await render(t, TicketScreen(id: draft.id, digital: true), dark: true);
      await shared.capture(t, 'payment-ticket-dark');
      await t.ensureVisible(find.textContaining('DEMO BOOKING').last);
      await t.pumpAndSettle();
      expect(
        find.text('Itinerari simulasi. Tidak berlaku untuk boarding.'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
}
