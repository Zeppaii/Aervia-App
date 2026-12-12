import 'dart:math';

import '../../flight_search/domain/flight.dart';
import '../../flight_search/domain/search_criteria.dart';

enum BookingStep {
  fare('Tarif'),
  passengers('Penumpang'),
  seats('Kursi'),
  baggage('Bagasi'),
  review('Ringkasan');

  const BookingStep(this.label);
  final String label;
  String get path => '/booking/$name';
}

class Traveller {
  const Traveller({this.name = '', this.birth});
  final String name;
  final DateTime? birth;
  bool get nameValid => name.trim().length >= 2;
  bool get valid =>
      nameValid &&
      birth != null &&
      birth!.year >= 1900 &&
      !birth!.isAfter(DateTime.now());
  String typeAt(DateTime date) {
    if (birth == null) return '';
    var age = date.year - birth!.year;
    if (date.month < birth!.month ||
        (date.month == birth!.month && date.day < birth!.day)) {
      age--;
    }
    return age < 2
        ? 'Bayi'
        : age < 12
        ? 'Anak'
        : 'Dewasa';
  }
}

class CabinSeat {
  const CabinSeat(
    this.number,
    this.price, {
    this.blocked = false,
    this.occupied = false,
  });
  final String number;
  final int price;
  final bool blocked, occupied;
  bool get available => !blocked && !occupied;
  int get row => int.parse(number.substring(0, number.length - 1));
  String get letter => number.substring(number.length - 1);
  String get position => switch (letter) {
    'A' || 'F' => 'Jendela',
    'C' || 'D' => 'Lorong',
    'B' || 'E' => 'Tengah',
    _ => 'Kursi',
  };
}

class BagOption {
  const BagOption(this.id, this.kg, this.price);
  final String id;
  final int kg, price;
}

class LegInventory {
  const LegInventory(this.fares, this.seats, this.bags);
  final List<FlightFare> fares;
  final List<CabinSeat> seats;
  final List<BagOption> bags;
}

class BookingLeg {
  const BookingLeg(
    this.flight,
    this.inventory,
    this.fare, {
    this.seats = const {},
    this.bags = const {},
  });
  final ScheduledFlight flight;
  final LegInventory inventory;
  final FlightFare fare;
  // Passenger numbers are one-based throughout the app and database.
  final Map<int, CabinSeat> seats;
  final Map<int, BagOption> bags;
  BookingLeg copy({
    FlightFare? fare,
    Map<int, CabinSeat>? seats,
    Map<int, BagOption>? bags,
  }) => BookingLeg(
    flight,
    inventory,
    fare ?? this.fare,
    seats: Map.unmodifiable(seats ?? this.seats),
    bags: Map.unmodifiable(bags ?? this.bags),
  );
  factory BookingLeg.reconcile(
    ScheduledFlight flight,
    LegInventory inventory,
    int count,
    BookingLeg? prior,
  ) {
    if (inventory.fares.isEmpty) throw StateError('Fare unavailable');
    final fare =
        inventory.fares.where((f) => f.id == prior?.fare.id).firstOrNull ??
        inventory.fares.first;
    final seats = <int, CabinSeat>{}, bags = <int, BagOption>{};
    if (prior != null) {
      for (final e in prior.seats.entries) {
        final seat = inventory.seats
            .where((s) => s.number == e.value.number && s.available)
            .firstOrNull;
        if (e.key <= count && seat != null) seats[e.key] = seat;
      }
      for (final e in prior.bags.entries) {
        final bag = inventory.bags.where((b) => b.id == e.value.id).firstOrNull;
        if (e.key <= count && bag != null) bags[e.key] = bag;
      }
    }
    return BookingLeg(
      flight,
      inventory,
      fare,
      seats: Map.unmodifiable(seats),
      bags: Map.unmodifiable(bags),
    );
  }
}

class BookingPrice {
  const BookingPrice(this.base, this.fees, this.seats, this.bags);
  final int base, fees, seats, bags;
  int get total => base + fees + seats + bags;
  factory BookingPrice.of(List<BookingLeg> legs, int count) {
    var base = 0, fees = 0, seats = 0, bags = 0;
    for (final leg in legs) {
      base += leg.fare.base * count;
      fees += leg.fare.fees * count;
      for (final s in leg.seats.values) {
        seats += s.price;
      }
      for (final b in leg.bags.values) {
        bags += b.price;
      }
    }
    return BookingPrice(base, fees, seats, bags);
  }
}

String newDraftId() {
  final rng = Random.secure();
  final bytes = List.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class BookingDraft {
  const BookingDraft({
    required this.id,
    required this.selection,
    required this.legs,
    required this.people,
    this.email = '',
    this.phone = '',
    this.step = BookingStep.fare,
    this.revision = 1,
  });
  final String id, email, phone;
  final int revision;
  final FlightSelection selection;
  final List<BookingLeg> legs;
  final List<Traveller> people;
  final BookingStep step;
  String get currency => 'IDR';
  int get count => selection.criteria.passengers;
  Iterable<Traveller> get passengers => people.take(count);
  BookingPrice get price => BookingPrice.of(legs, count);
  bool get emailValid =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim());
  String get normalizedPhone => phone.replaceAll(RegExp(r'[\s()-]'), '');
  bool get phoneValid => RegExp(r'^\+?\d{7,15}$').hasMatch(normalizedPhone);
  bool get detailsValid =>
      passengers.every((p) => p.valid) && emailValid && phoneValid;
  BookingDraft copy({
    List<BookingLeg>? legs,
    List<Traveller>? people,
    String? email,
    String? phone,
    BookingStep? step,
  }) => BookingDraft(
    id: id,
    selection: selection,
    legs: List.unmodifiable(legs ?? this.legs),
    people: List.unmodifiable(people ?? this.people),
    email: email ?? this.email,
    phone: phone ?? this.phone,
    step: step ?? this.step,
    revision: revision + 1,
  );
  Map<String, dynamic> get submission => {
    'p_id': id,
    'p_revision': revision,
    'p_email': email.trim(),
    'p_phone': normalizedPhone,
    'p_passengers': [
      for (final p in passengers)
        {'name': p.name.trim(), 'birth': calendarDate(p.birth!)},
    ],
    'p_segments': [
      for (final leg in legs)
        {
          'flight': leg.flight.id,
          'fare': leg.fare.id,
          'seats': [
            for (final e in leg.seats.entries)
              {'passenger': e.key, 'number': e.value.number},
          ],
          'bags': [
            for (final e in leg.bags.entries)
              {'passenger': e.key, 'option': e.value.id},
          ],
        },
    ],
    'p_expected': price.total,
  };
}
