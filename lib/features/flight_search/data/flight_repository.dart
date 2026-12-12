import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../home/domain/airport.dart';
import '../domain/flight.dart';
import '../domain/search_criteria.dart';

class DemoFlights implements FlightRepository {
  DemoFlights({DateTime Function()? clock}) : clock = clock ?? DateTime.now;
  final DateTime Function() clock;
  List<Map<String, dynamic>>? _templates;
  String _zone(String airport) => Airport.domestic[airport]!.zone;
  int _offset(String airport) => _zone(airport) == 'Asia/Makassar' ? 8 : 7;
  @override
  Future<List<ScheduledFlight>> search(FlightQuery query) async {
    if (!Airport.domestic.containsKey(query.origin) ||
        !Airport.domestic.containsKey(query.destination)) {
      return [];
    }
    final rows = _templates ??= (jsonDecode(
      await rootBundle.loadString('assets/demo/schedule.json', cache: false),
    ) as List).cast<Map<String, dynamic>>();
    final now = clock().toUtc();
    final start = travelDay(now.add(const Duration(hours: 7)));
    final end = shiftDay(start, 28);
    final flights = <ScheduledFlight>[];
    for (var d = query.first; !d.isAfter(query.last); d = shiftDay(d, 1)) {
      if (d.isBefore(start) || !d.isBefore(end)) continue;
      for (final row in rows) {
        if (row['origin'] != query.origin ||
            row['destination'] != query.destination ||
            (row['code'] == 'SL' && d.weekday == DateTime.sunday)) {
          continue;
        }
        final local = DateTime.utc(d.year, d.month, d.day, 0, row['minute']);
        final departure = local.subtract(
          Duration(hours: _offset(query.origin)),
        );
        if (!departure.isAfter(now)) continue;
        final arrival = departure.add(Duration(minutes: row['duration']));
        final price = (row['price'] as int) + (d.weekday % 3) * 25000 + 65000;
        final id = "${row['number']}/${calendarDate(d)}";
        flights.add(
          ScheduledFlight(
            cabin: query.cabin,
            id: id,
            code: row['code'],
            airline: row['airline'],
            number: row['number'],
            origin: query.origin,
            destination: query.destination,
            departure: departure,
            arrival: arrival,
            departLocal: local,
            arriveLocal: arrival.add(
              Duration(hours: _offset(query.destination)),
            ),
            originZone: _zone(query.origin),
            destinationZone: _zone(query.destination),
            via: row['via'],
            layover: row['layover'],
            stops: row['via'] == null ? 0 : 1,
            fares: query.cabin == Cabin.business
                ? [
                    FlightFare('$id/business', 'Business', price + 920000, [
                      'Kabin 10 kg',
                      'Bagasi 25 kg',
                      'Kursi standar termasuk',
                    ], fees: 65000),
                  ]
                : [
                    FlightFare('$id/light', 'Light', price, [
                      'Kabin 7 kg',
                      'Tanpa bagasi tercatat',
                      'Kursi standar termasuk',
                    ], fees: 65000),
                    FlightFare('$id/flex', 'Flex', price + 220000, [
                      'Kabin 7 kg',
                      'Bagasi 15 kg',
                      'Kursi standar termasuk',
                    ], fees: 65000),
                  ],
          ),
        );
      }
    }
    return flights;
  }
}

class SupabaseFlights implements FlightRepository {
  SupabaseFlights(this.client);
  final SupabaseClient client;
  @override
  Future<List<ScheduledFlight>> search(FlightQuery q) async {
    final rows = await client.rpc<List<dynamic>>(
      'search_demo_flights',
      params: {
        'p_origin': q.origin,
        'p_destination': q.destination,
        'p_start': calendarDate(q.first),
        'p_end': calendarDate(q.last),
        'p_cabin': q.cabin.name,
      },
    );
    return [for (final row in rows) ScheduledFlight.fromMap(row, q.cabin)];
  }
}

final flightRepositoryProvider = Provider<FlightRepository>(
  (ref) => DemoFlights(),
);
final flightWindowProvider = FutureProvider.autoDispose
    .family<List<ScheduledFlight>, FlightQuery>(
      (ref, q) => ref
          .watch(flightRepositoryProvider)
          .search(q)
          .timeout(const Duration(seconds: 12)),
      retry: (_, _) => null,
    );
