import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aervia/app/theme/aervia_theme.dart';
import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/flight_search/presentation/flight_results.dart';
import 'package:aervia/features/flight_search/presentation/flight_ticket.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show capture, frame, tap, viewport;

class FlakyRepository implements FlightRepository {
  FlakyRepository(this.delegate);
  final FlightRepository delegate;
  int calls = 0;
  @override
  Future<List<ScheduledFlight>> search(FlightQuery q) async {
    if (++calls == 1) throw TimeoutException('fixture');
    return delegate.search(q);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mobileDemo = DemoFlights();
  setUpAll(() async {
    await mobileDemo.search((
      origin: 'CGK',
      destination: 'DPS',
      first: travelDay(DateTime.now()),
      last: travelDay(DateTime.now()),
      cabin: Cabin.economy,
    ));
    for (final (name, path) in [
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(name)..addFont(rootBundle.load(path))).load();
    }
  });
  final day = DateTime(2030, 1, 7);
  final repo = DemoFlights(clock: () => DateTime.utc(2030, 1, 6));
  FlightQuery window(
    DateTime first, {
    String from = 'CGK',
    String to = 'DPS',
    Cabin cabin = Cabin.economy,
  }) =>
      (origin: from, destination: to, first: first, last: first, cabin: cabin);
  test(
    'expanded airports have bookable return routes and airport-local times',
    () async {
      for (final (code, hours) in [
        ('KNO', 7),
        ('YIA', 7),
        ('UPG', 8),
        ('BPN', 8),
        ('LOP', 8),
      ]) {
        final out = (await repo.search(window(day, to: code))).single;
        final back = (await repo.search(window(day, from: code, to: 'CGK')))
            .single;
        expect(out.fares, isNotEmpty);
        expect(
          back.departLocal.hour,
          (back.departure.toUtc().hour + hours) % 24,
        );
      }
    },
  );
  test('offline and SQL template inventories match', () async {
    final sql = await File('supabase/seed.sql').readAsString();
    final seed = sql.split(r'$schedule$')[1];
    expect(
      jsonDecode(await rootBundle.loadString('assets/demo/schedule.json')),
      jsonDecode(seed),
    );
  });
  test(
    'local dates, airport zones, cabin fares and finite inventory',
    () async {
      final flights = await repo.search(window(day));
      expect(flights.length, 4);
      final transit = flights.singleWhere((f) => f.stops == 1);
      expect(
        [
          transit.via,
          transit.layover,
          transit.departLocal.hour,
          transit.arriveLocal.hour,
          transit.minutes,
        ],
        ['SUB', 55, 10, 14, 210],
      );
      expect(transit.price, 725000);
      expect(
        (await repo.search(window(day, cabin: Cabin.business)))
            .singleWhere((f) => f.number == transit.number)
            .price,
        transit.price + 920000,
      );
      expect(await repo.search(window(shiftDay(day, 32))), isEmpty);
      expect(await repo.search(window(day, from: 'XXX')), isEmpty);
      expect(
        (await repo.search(window(day, from: 'SUB'))).first.destination,
        'DPS',
      );
    },
  );
  test('four orderings and all five filters use flight values', () async {
    final flights = await repo.search(window(day));
    for (final (order, first) in [
      (FlightOrder.recommended, 'AV209'),
      (FlightOrder.cheapest, 'NL341'),
      (FlightOrder.fastest, 'SL511'),
      (FlightOrder.earliest, 'AV207'),
    ]) {
      expect(
        orderedFlights(flights, const FlightFilters(), order).first.number,
        first,
      );
    }
    for (final filter in [
      const FlightFilters(minPrice: 710000, maxPrice: 730000),
      const FlightFilters(airlines: {'NL'}),
      const FlightFilters(stops: 1),
      const FlightFilters(departFrom: 10, departUntil: 11),
      const FlightFilters(arriveFrom: 14, arriveUntil: 15),
    ]) {
      expect(filter.count, 1);
      expect(flights.where(filter.accepts).single.number, 'NL341');
    }
    expect(flights.where(const FlightFilters(maxPrice: 1).accepts), isEmpty);
  });
  test('one-way and reverse itinerary enforce dates, UTC chronology and party totals', () async {
    SearchCriteria c(DateTime? back) => SearchCriteria(
      origin: 'CGK',
      destination: 'DPS',
      departure: day,
      returnDate: back,
      passengers: 3,
      cabin: Cabin.economy,
    );
    final outbound = (await repo.search(window(day))).first;
    final returns = await repo.search(window(day, from: 'DPS', to: 'CGK'));
    expect(FlightSelection(c(null), outbound).total, outbound.price * 3);
    expect(() => FlightSelection(c(day), outbound), throwsArgumentError);
    expect(
      () => FlightSelection(c(day), outbound, returns.first),
      throwsArgumentError,
    );
    expect(
      () => FlightSelection(c(day), outbound, outbound),
      throwsArgumentError,
    );
    expect(
      FlightSelection(c(day), outbound, returns.last).total,
      (outbound.price + returns.last.price) * 3,
    );
  });

  DateTime nextMonday() {
    final now = travelDay(DateTime.now());
    return shiftDay(now, 8 - now.weekday);
  }

  Future<void> mount(
    WidgetTester t, {
    bool round = false,
    bool compact = false,
    FlightRepository? source,
  }) async {
    viewport(t, compact ? const Size(320, 640) : const Size(390, 844));
    if (compact) {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      t.view.padding = const FakeViewPadding(top: 20, bottom: 12);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.resetPadding);
    }
    final c = SearchCriteria(
      origin: 'CGK',
      destination: 'DPS',
      departure: nextMonday(),
      returnDate: round ? shiftDay(nextMonday(), 2) : null,
      passengers: 2,
      cabin: Cabin.economy,
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          flightRepositoryProvider.overrideWithValue(source ?? mobileDemo),
        ],
        child: RepaintBoundary(
          key: frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('id'),
            supportedLocales: const [Locale('id')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: compact ? Aviation.darkTheme : Aviation.theme,
            home: FlightResults(c),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'results display, sort, detail, filter, date change and one-way selection',
    (t) async {
      await mount(t);
      expect(
        find.text('4 penerbangan'),
        findsOneWidget,
        reason: t
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(' | '),
      );
      await capture(t, 'results-light');
      await tap(t, find.text('Rekomendasi'));
      await capture(t, 'sorting');
      await tap(t, find.text('Termurah'));
      expect(
        t
            .widgetList<FlightTicket>(find.byType(FlightTicket))
            .first
            .flight
            .number,
        'NL341',
      );
      await tap(t, find.text('Detail').first);
      expect(find.textContaining('55m'), findsWidgets);
      await capture(t, 'results-detail');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, find.text('Pilih').first);
      expect(find.text('Pilihan penerbangan'), findsOneWidget);
      await tap(t, find.text('Kembali ke hasil'));
      expect(find.text('Terpilih'), findsOneWidget);
      await tap(t, find.widgetWithText(ActionChip, 'Filter'));
      await tap(t, find.text('1 transit'));
      await tap(t, find.text('Terapkan filter'));
      expect(find.text('1 penerbangan'), findsOneWidget);
      await tap(t, find.widgetWithText(ActionChip, 'Filter (1)'));
      await t.enterText(find.widgetWithText(TextField, 'Maksimum'), '1');
      await tap(t, find.text('Terapkan filter'));
      expect(find.text('Tidak ada hasil yang cocok'), findsOneWidget);
      await tap(t, find.text('Hapus filter'));
      final next = shiftDay(nextMonday(), 1);
      await tap(t, find.text('${next.day}').first);
      expect(
        t
            .widgetList<FlightTicket>(find.byType(FlightTicket))
            .first
            .flight
            .onDay(next),
        isTrue,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'round trip keeps outbound and return after dismissing details and summary',
    (t) async {
      await mount(t, round: true);
      await tap(t, find.text('Pilih').first);
      expect(find.text('Tanggal pulang'), findsOneWidget);
      await tap(t, find.text('Pilih').first);
      expect(find.text('Pilihan penerbangan'), findsOneWidget);
      expect(find.text('CGK → DPS'), findsOneWidget);
      expect(find.text('DPS → CGK'), findsOneWidget);
      await tap(t, find.text('Kembali ke hasil'));
      expect(find.text('Terpilih'), findsOneWidget);
      await tap(t, find.text('Pergi'));
      expect(find.text('Terpilih'), findsOneWidget);
      await tap(t, find.text('Pulang'));
      expect(find.text('Terpilih'), findsOneWidget);
    },
  );
  testWidgets(
    'timeout with retry, compact dark layout, horizontal dates and filter keyboard',
    (t) async {
      final source = FlakyRepository(mobileDemo);
      await mount(t, compact: true, source: source);
      expect(find.text('Pencarian melewati batas waktu'), findsOneWidget);
      await tap(t, find.text('Coba lagi'));
      expect(
        find.text('4 penerbangan'),
        findsOneWidget,
        reason: t
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(' | '),
      );
      await capture(t, 'results-compact-dark');
      await t.ensureVisible(find.text('NL341'));
      await t.pumpAndSettle();
      await capture(t, 'results-ticket-compact');
      await t.drag(find.byType(ListView), const Offset(0, 3800));
      await t.pumpAndSettle();
      await t.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(-260, 0),
      );
      await t.pumpAndSettle();
      await tap(t, find.widgetWithText(ActionChip, 'Filter'));
      final price = find.widgetWithText(TextField, 'Minimum');
      await t.ensureVisible(price);
      await t.enterText(price, '800000');
      t.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      await t.ensureVisible(price);
      await capture(t, 'results-filter-compact');
      await tap(t, find.text('Terapkan filter'));
      expect(find.text('Filter (1)'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
