import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/airport_sources.dart';
import '../domain/airport.dart';

final airportRepositoryProvider = Provider<AirportRepository>(
  (ref) => const DemoAirports(),
);
final airportsProvider = FutureProvider.autoDispose<List<Airport>>(
  (ref) => ref.watch(airportRepositoryProvider).list(),
  retry: (count, error) => null,
);
