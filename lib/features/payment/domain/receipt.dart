import '../../booking/domain/booking_draft.dart';
import '../../flight_search/domain/search_criteria.dart';

enum PaymentMethod {
  qris('QRIS'),
  virtualAccount('Virtual Account'),
  wallet('E-wallet'),
  card('Kartu debit / kredit');

  const PaymentMethod(this.label);
  final String label;
}

enum PaymentStage { pending, processing, failed, successful }

typedef TicketPassenger = ({String name, String? seat, int kg});

DateTime _legacyInstant(String wall, String zone) {
  // Historical demo receipts contain wall-clock fields, including local adapter values ending in Z.
  final hours = switch (zone) {
    'Asia/Jakarta' => 7,
    'Asia/Makassar' => 8,
    'Asia/Jayapura' => 9,
    _ => throw FormatException('Unknown historical airport zone'),
  };
  return DateTime.parse('${wall.replaceFirst(RegExp(r'Z$'), '')}Z')
      .subtract(Duration(hours: hours));
}

enum TripCategory {
  upcoming('Mendatang'),
  completed('Selesai'),
  cancelled('Dibatalkan');

  const TripCategory(this.label);
  final String label;
}

class TicketLeg {
  TicketLeg.fromJson(Map<String, dynamic> j)
    : flight = j['flight'],
      departureUtc = j['departUtc'] == null
          ? _legacyInstant(j['depart'], j['originZone'])
          : DateTime.parse(j['departUtc']).toUtc(),
      arrivalUtc = j['arriveUtc'] == null
          ? _legacyInstant(j['arrive'], j['destinationZone'])
          : DateTime.parse(j['arriveUtc']).toUtc(),
      airline = j['airline'],
      number = j['number'],
      origin = j['origin'],
      destination = j['destination'],
      depart = DateTime.parse(j['depart']),
      arrive = DateTime.parse(j['arrive']),
      originZone = j['originZone'],
      destinationZone = j['destinationZone'],
      minutes = j['minutes'],
      stops = j['stops'],
      cabin = Cabin.values.byName(j['cabin']),
      family = j['family'],
      benefits = List<String>.from(j['benefits']),
      people = [
        for (final p in j['people'])
          (
            name: p['name'] as String,
            seat: p['seat'] as String?,
            kg: p['kg'] as int,
          ),
      ];
  final String flight,
      airline,
      number,
      origin,
      destination,
      originZone,
      destinationZone,
      family;
  final DateTime depart, arrive;
  final DateTime departureUtc, arrivalUtc;
  final int minutes, stops;
  final Cabin cabin;
  final List<String> benefits;
  final List<TicketPassenger> people;
  String get route => '$origin → $destination';
}

class BookingReceipt {
  BookingReceipt.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      cancelledAt = DateTime.tryParse(j['cancelledAt'] as String? ?? '')
          ?.toUtc(),
      confirmedStatus = (j['status'] ?? 'confirmed') == 'confirmed',
      cancelled = j['status'] == 'cancelled_demo',
      price = j['price'] == null
          ? null
          : BookingPrice(
              j['price']['base'],
              j['price']['fees'],
              j['price']['seats'],
              j['price']['bags'],
            ),
      reference = j['reference'],
      confirmed = DateTime.parse(j['confirmed']).toUtc(),
      local = j['local'],
      total = j['total'],
      method = j['method'],
      legs = [for (final l in j['legs']) TicketLeg.fromJson(l)];
  final String id, reference, method;
  final bool local;
  final int total;
  final bool cancelled, confirmedStatus;
  final DateTime? cancelledAt;
  bool canCancel(DateTime now) =>
      confirmedStatus &&
      legs.isNotEmpty &&
      legs.every((leg) => leg.departureUtc.isAfter(now));
  final BookingPrice? price;
  TripCategory category(DateTime now) => cancelled
      ? TripCategory.cancelled
      : now.isBefore(legs.last.arrivalUtc)
      ? TripCategory.upcoming
      : TripCategory.completed;
  TicketLeg activeLeg(DateTime now) =>
      legs.where((l) => now.isBefore(l.arrivalUtc)).firstOrNull ?? legs.last;
  final DateTime confirmed;
  final List<TicketLeg> legs;
  String get source => local ? 'Demo lokal' : 'Demo akun Aervia';
  String get shareText => [
    'AERVIA · DEMO BOOKING',
    reference,
    if (cancelled) 'Perjalanan dibatalkan',
    source,
    for (final l in legs)
      '${l.route} · ${l.airline} ${l.number} · ${calendarDate(l.depart)}',
    'Itinerari simulasi. Tidak berlaku untuk boarding.',
  ].join('\n');

  static Map<String, dynamic> localSnapshot(
    BookingDraft draft,
    String reference,
  ) => {
    'id': draft.id,
    'reference': reference,
    'local': true,
    'confirmed': DateTime.now().toUtc().toIso8601String(),
    'total': draft.price.total,
    'price': {
      'base': draft.price.base,
      'fees': draft.price.fees,
      'seats': draft.price.seats,
      'bags': draft.price.bags,
    },
    'legs': [
      for (final leg in draft.legs)
        {
          'flight': leg.flight.id,
          'airline': leg.flight.airline,
          'number': leg.flight.number,
          'origin': leg.flight.origin,
          'destination': leg.flight.destination,
          'depart': leg.flight.departLocal.toIso8601String(),
          'departUtc': leg.flight.departure.toUtc().toIso8601String(),
          'arriveUtc': leg.flight.arrival.toUtc().toIso8601String(),
          'arrive': leg.flight.arriveLocal.toIso8601String(),
          'originZone': leg.flight.originZone,
          'destinationZone': leg.flight.destinationZone,
          'minutes': leg.flight.minutes,
          'stops': leg.flight.stops,
          'cabin': leg.flight.cabin.name,
          'family': leg.fare.family,
          'benefits': leg.fare.benefits,
          'people': [
            for (var i = 0; i < draft.count; i++)
              {
                'name': draft.people[i].name.trim(),
                'seat': leg.seats[i + 1]?.number,
                'kg': leg.bags[i + 1]?.kg ?? 0,
              },
          ],
        },
    ],
  };
}
