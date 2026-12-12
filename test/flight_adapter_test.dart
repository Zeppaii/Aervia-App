import 'dart:convert';
import 'dart:io';

import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('PostgREST adapter sends a bounded cabin query and reads local wall times, fare IDs and fees', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    late Map<String, dynamic> params;
    late String path;
    server.listen((request) async {
      path = request.uri.path;
      params = jsonDecode(await utf8.decoder.bind(request).join());
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode([
          {
            'id': 'flight-1',
            'number': 'NL341',
            'code': 'NL',
            'airline': 'Nusa Lintas Indonesia',
            'origin': 'CGK',
            'destination': 'DPS',
            'depart': '2030-01-07T03:00:00+00:00',
            'arrive': '2030-01-07T06:30:00+00:00',
            'depart_local': '2030-01-07T10:00:00',
            'arrive_local': '2030-01-07T14:30:00',
            'origin_zone': 'Asia/Jakarta',
            'destination_zone': 'Asia/Makassar',
            'stops': 1,
            'via': 'SUB',
            'layover': 55,
            'aircraft': null,
            'fares': [
              {
                'id': 'fare-1',
                'total': 725000,
                'family': 'Light',
                'benefits': ['Kabin 7 kg'],
              },
            ],
          },
        ]),
      );
      await request.response.close();
    });
    final client = SupabaseClient('http://127.0.0.1:${server.port}', 'fixture');
    addTearDown(client.dispose);
    final flights = await SupabaseFlights(client).search((
      origin: 'CGK',
      destination: 'DPS',
      first: DateTime(2030, 1, 7),
      last: DateTime(2030, 1, 13),
      cabin: Cabin.economy,
    ));
    expect(path, '/rest/v1/rpc/search_demo_flights');
    expect(params, {
      'p_origin': 'CGK',
      'p_destination': 'DPS',
      'p_start': '2030-01-07',
      'p_end': '2030-01-13',
      'p_cabin': 'economy',
    });
    final flight = flights.single;
    expect(
      [
        flight.fares.first.id,
        flight.price,
        flight.minutes,
        flight.departLocal.hour,
        flight.arriveLocal.hour,
        flight.aircraft,
        flight.cabin,
      ],
      ['fare-1', 725000, 210, 10, 14, null, Cabin.economy],
    );
  });
}
