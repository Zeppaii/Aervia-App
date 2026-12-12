enum Cabin {
  economy('Ekonomi'),
  business('Bisnis');

  const Cabin(this.label);
  final String label;
}

DateTime travelDay(DateTime date) => DateTime(date.year, date.month, date.day);
String calendarDate(DateTime date) => date.toIso8601String().split('T').first;
DateTime? _readDay(String? raw) {
  if (raw == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) return null;
  final value = DateTime.tryParse(raw);
  return value != null && calendarDate(value) == raw ? value : null;
}

class SearchCriteria {
  const SearchCriteria({
    required this.origin,
    required this.destination,
    required this.departure,
    this.returnDate,
    required this.passengers,
    required this.cabin,
  });
  final String origin, destination;
  final DateTime departure;
  final DateTime? returnDate;
  final int passengers;
  final Cabin cabin;
  String? validate(DateTime today) {
    final iata = RegExp(r'^[A-Z]{3}$');
    if (!iata.hasMatch(origin) || !iata.hasMatch(destination)) {
      return 'Pilih bandara asal dan tujuan.';
    }
    if (origin == destination) return 'Bandara asal dan tujuan harus berbeda.';
    if (departure.isBefore(travelDay(today))) {
      return 'Pilih tanggal berangkat hari ini atau setelahnya.';
    }
    if (returnDate?.isBefore(departure) ?? false) {
      return 'Tanggal pulang harus sama atau setelah keberangkatan.';
    }
    if (passengers < 1 || passengers > 9) return 'Pilih 1–9 penumpang.';
    return null;
  }

  Uri get uri => Uri(
    path: '/search/results',
    queryParameters: {
      'from': origin,
      'to': destination,
      'depart': calendarDate(departure),
      if (returnDate != null) 'return': calendarDate(returnDate!),
      'pax': '$passengers',
      'cabin': cabin.name,
    },
  );
  static SearchCriteria? fromUri(Uri uri, {required DateTime today}) {
    final p = uri.queryParameters;
    final depart = _readDay(p['depart']), back = _readDay(p['return']);
    final cabin = Cabin.values.where((v) => v.name == p['cabin']).firstOrNull;
    final pax = int.tryParse(p['pax'] ?? '');
    if (depart == null ||
        cabin == null ||
        pax == null ||
        (p.containsKey('return') && back == null)) {
      return null;
    }
    final criteria = SearchCriteria(
      origin: p['from'] ?? '',
      destination: p['to'] ?? '',
      departure: depart,
      returnDate: back,
      passengers: pax,
      cabin: cabin,
    );
    return criteria.validate(today) == null ? criteria : null;
  }
}
