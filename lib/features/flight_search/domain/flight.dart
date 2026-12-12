import 'search_criteria.dart';

typedef FlightQuery = ({
  String origin,
  String destination,
  DateTime first,
  DateTime last,
  Cabin cabin,
});
DateTime shiftDay(DateTime day, int offset) =>
    DateTime(day.year, day.month, day.day + offset);

class FlightFare {
  const FlightFare(
    this.id,
    this.family,
    this.total,
    this.benefits, {
    this.fees = 0,
  });
  final int fees;
  int get base => total - fees;
  final String id, family;
  final int total;
  final List<String> benefits;
  factory FlightFare.fromMap(Map<String, dynamic> row) => FlightFare(
    row['id'] as String,
    row['family'] as String,
    row['total'] as int,
    List<String>.from(row['benefits'] as List),
  );
}

class ScheduledFlight {
  const ScheduledFlight({
    required this.id,
    required this.code,
    required this.airline,
    required this.number,
    required this.origin,
    required this.destination,
    required this.departure,
    required this.arrival,
    required this.departLocal,
    required this.arriveLocal,
    required this.originZone,
    required this.destinationZone,
    required this.stops,
    required this.fares,
    required this.cabin,
    this.via,
    this.layover,
    this.aircraft,
  });
  final String id,
      code,
      airline,
      number,
      origin,
      destination,
      originZone,
      destinationZone;
  final DateTime departure, arrival;
  // UTC containers for wall-clock fields. Never compare these across airports.
  final DateTime departLocal, arriveLocal;
  final int stops;
  final String? via, aircraft;
  final int? layover;
  final List<FlightFare> fares;
  final Cabin cabin;
  int get price => fares.first.total;
  int get minutes => arrival.difference(departure).inMinutes;
  bool onDay(DateTime d) =>
      departLocal.year == d.year &&
      departLocal.month == d.month &&
      departLocal.day == d.day;
  bool canFollow(ScheduledFlight outbound) =>
      id != outbound.id &&
      cabin == outbound.cabin &&
      origin == outbound.destination &&
      destination == outbound.origin &&
      departure.isAfter(outbound.arrival);
  factory ScheduledFlight.fromMap(Map<String, dynamic> row, Cabin cabin) =>
      ScheduledFlight(
        cabin: cabin,
        id: row['id'],
        code: row['code'],
        airline: row['airline'],
        number: row['number'],
        origin: row['origin'],
        destination: row['destination'],
        departure: DateTime.parse(row['depart']).toUtc(),
        arrival: DateTime.parse(row['arrive']).toUtc(),
        departLocal: DateTime.parse('${row['depart_local']}Z'),
        arriveLocal: DateTime.parse('${row['arrive_local']}Z'),
        originZone: row['origin_zone'],
        destinationZone: row['destination_zone'],
        stops: row['stops'],
        via: row['via'],
        layover: row['layover'],
        aircraft: row['aircraft'],
        fares: [for (final f in row['fares']) FlightFare.fromMap(f)],
      );
}

abstract interface class FlightRepository {
  Future<List<ScheduledFlight>> search(FlightQuery query);
}

enum FlightOrder {
  recommended('Rekomendasi'),
  cheapest('Termurah'),
  fastest('Tercepat'),
  earliest('Paling pagi');

  const FlightOrder(this.label);
  final String label;
}

class FlightFilters {
  const FlightFilters({
    this.airlines = const {},
    this.minPrice,
    this.maxPrice,
    this.stops,
    this.departFrom = 0,
    this.departUntil = 24,
    this.arriveFrom = 0,
    this.arriveUntil = 24,
  });
  final Set<String> airlines;
  final int? minPrice, maxPrice, stops;
  final int departFrom, departUntil, arriveFrom, arriveUntil;
  int get count => [
    airlines.isNotEmpty,
    minPrice != null || maxPrice != null,
    stops != null,
    departFrom != 0 || departUntil != 24,
    arriveFrom != 0 || arriveUntil != 24,
  ].where((v) => v).length;
  bool accepts(ScheduledFlight f) =>
      (airlines.isEmpty || airlines.contains(f.code)) &&
      (minPrice == null || f.price >= minPrice!) &&
      (maxPrice == null || f.price <= maxPrice!) &&
      (stops == null || (stops == 2 ? f.stops >= 2 : f.stops == stops)) &&
      f.departLocal.hour >= departFrom &&
      f.departLocal.hour < departUntil &&
      f.arriveLocal.hour >= arriveFrom &&
      f.arriveLocal.hour < arriveUntil;
}

List<ScheduledFlight> orderedFlights(
  Iterable<ScheduledFlight> source,
  FlightFilters filters,
  FlightOrder order,
) {
  final result = source.where(filters.accepts).toList();
  result.sort((a, b) {
    final cmp = switch (order) {
      FlightOrder.cheapest => a.price.compareTo(b.price),
      FlightOrder.fastest => a.minutes.compareTo(b.minutes),
      FlightOrder.earliest => a.departure.compareTo(b.departure),
      FlightOrder.recommended =>
        (a.price + a.minutes * 2000 + a.stops * 150000).compareTo(
          b.price + b.minutes * 2000 + b.stops * 150000,
        ),
    };
    if (cmp != 0) return cmp;
    final time = a.departure.compareTo(b.departure);
    return time != 0 ? time : a.id.compareTo(b.id);
  });
  return result;
}

class FlightSelection {
  FlightSelection(this.criteria, this.outbound, [this.inbound]) {
    if (outbound.cabin != criteria.cabin ||
        outbound.origin != criteria.origin ||
        outbound.destination != criteria.destination ||
        !outbound.onDay(criteria.departure) ||
        (criteria.returnDate == null) != (inbound == null) ||
        (inbound != null &&
            (!inbound!.canFollow(outbound) ||
                !inbound!.onDay(criteria.returnDate!)))) {
      throw ArgumentError('Incompatible itinerary');
    }
  }
  final SearchCriteria criteria;
  final ScheduledFlight outbound;
  final ScheduledFlight? inbound;
  int get total =>
      (outbound.price + (inbound?.price ?? 0)) * criteria.passengers;
}
