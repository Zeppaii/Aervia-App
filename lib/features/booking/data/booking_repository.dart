import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../flight_search/domain/flight.dart';
import '../../flight_search/domain/search_criteria.dart';
import '../domain/booking_draft.dart';
import '../../profile/data/travel_library.dart';

abstract interface class BookingRepository {
  Future<LegInventory> inventory(ScheduledFlight flight);
  Future<List<Traveller>> travellers();
  Future<void> save(BookingDraft draft);
}

class DemoBooking implements BookingRepository {
  const DemoBooking({this.claimedSeats});
  final Set<String> Function(String flight)? claimedSeats;
  @override
  Future<List<Traveller>> travellers() async => [];
  @override
  Future<void> save(BookingDraft draft) async {}
  @override
  Future<LegInventory> inventory(ScheduledFlight flight) async {
    final business = flight.cabin == Cabin.business;
    final occupied = {
      '2D',
      '6A',
      '9E',
      '14F',
      ...?claimedSeats?.call(flight.id),
    };
    const blocked = {'7C', '16B'};
    final seats = <CabinSeat>[];
    for (var row = business ? 1 : 4; row <= (business ? 3 : 19); row++) {
      for (final letter in (business ? 'ACDF' : 'ABCDEF').split('')) {
        final n = '$row$letter';
        seats.add(
          CabinSeat(
            n,
            {1, 4, 5}.contains(row) ? 80000 : 0,
            occupied: occupied.contains(n),
            blocked: blocked.contains(n),
          ),
        );
      }
    }
    return LegInventory(flight.fares, seats, [
      BagOption('${flight.id}/10', 10, 150000),
      BagOption('${flight.id}/20', 20, 250000),
    ]);
  }
}

class ConnectedBooking implements BookingRepository {
  ConnectedBooking(this.client);
  final SupabaseClient client;
  @override
  Future<LegInventory> inventory(ScheduledFlight f) async {
    final data = await Future.wait<List<dynamic>>([
      client
          .from('fare_options')
          .select('id,family,fare_idr,fees_idr,benefits')
          .eq('flight_id', f.id)
          .eq('cabin', f.cabin.name),
      client.rpc<List<dynamic>>(
        'booking_cabin',
        params: {'p_flight': f.id, 'p_cabin': f.cabin.name},
      ),
      client
          .from('baggage_options')
          .select('id,kilograms,price_idr')
          .eq('flight_id', f.id)
          .order('kilograms'),
    ]).timeout(const Duration(seconds: 15));
    final fares = [
      for (final r in data[0])
        FlightFare(
          r['id'],
          r['family'],
          (r['fare_idr'] as int) + (r['fees_idr'] as int),
          List<String>.from(r['benefits']),
          fees: r['fees_idr'],
        ),
    ]..sort((a, b) => a.total.compareTo(b.total));
    return LegInventory(
      fares,
      [
        for (final r in data[1])
          CabinSeat(
            r['seat_number'],
            r['price_idr'],
            blocked: r['blocked'],
            occupied: r['occupied'],
          ),
      ],
      [
        for (final r in data[2])
          BagOption(r['id'], r['kilograms'], r['price_idr']),
      ],
    );
  }

  @override
  Future<List<Traveller>> travellers() async {
    final user = client.auth.currentUser?.id;
    if (user == null) return [];
    final rows = await client
        .from('travellers')
        .select('full_name,birth_date')
        .eq('user_id', user)
        .order('full_name')
        .timeout(const Duration(seconds: 15));
    return [
      for (final r in rows)
        Traveller(name: r['full_name'], birth: DateTime.parse(r['birth_date'])),
    ];
  }

  @override
  Future<void> save(BookingDraft draft) async {
    await client
        .rpc('save_booking_draft', params: draft.submission)
        .timeout(const Duration(seconds: 18));
  }
}

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => const DemoBooking(),
);
final savedTravellersProvider = FutureProvider.autoDispose<List<Traveller>>(
  (ref) async => [
    for (final row in await ref.watch(travellersListProvider.future))
      row.person,
  ],
  retry: (_, _) => null,
);
