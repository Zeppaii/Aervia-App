import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/airport.dart';

class DemoAirports implements AirportRepository {
  const DemoAirports();
  @override
  Future<List<Airport>> list() async => const [
    Airport('CGK', 'Jakarta', 'Soekarno-Hatta'),
    Airport('DPS', 'Denpasar', 'I Gusti Ngurah Rai'),
  ];
}

class SupabaseAirports implements AirportRepository {
  SupabaseAirports(this._client);
  final SupabaseClient _client;
  @override
  Future<List<Airport>> list() async {
    final rows = await _client
        .from('airports')
        .select('code,city,name')
        .order('code');
    return [
      for (final row in rows)
        Airport(
          row['code'] as String,
          row['city'] as String,
          row['name'] as String,
        ),
    ];
  }
}
