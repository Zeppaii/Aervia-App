import 'dart:convert';
import 'dart:io';

import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/features/payment/domain/receipt.dart';
import 'package:aervia/features/profile/data/travel_library.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'travel_library_test.dart' show ticketFixture;

void main() {
  test('account history and secure offline reads stay bound to the current SDK identity', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const cache = FlutterSecureStorage();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    const a = '27000000-0000-4000-8000-000000000001',
        b = '27000000-0000-4000-8000-000000000002';
    final json = ticketFixture(
      '27000000-0000-4000-8000-000000000003',
      DateTime.now().toUtc(),
    )..['local'] = false;
    var rowsRead = 0;
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      Object result;
      switch (request.uri.path.split('/').last) {
        case 'token':
          final email = jsonDecode(body)['email'];
          result = {
            'access_token': 'fixture-token',
            'token_type': 'bearer',
            'refresh_token': 'fixture-refresh',
            'expires_in': 3600,
            'user': {
              'id': email == 'one@example.test' ? a : b,
              'aud': 'authenticated',
              'email': email,
            },
          };
        case 'payment_attempts':
          expect(request.uri.queryParameters['bookings.user_id'], 'eq.$a');
          rowsRead++;
          result = [
            {
              'receipt': json,
              'bookings': {'status': 'cancelled_demo', 'user_id': a},
            },
          ];
        case 'cancel_demo_booking':
          final args = jsonDecode(body);
          expect(args['p_booking_id'], json['id']);
          expect(args['p_reference'], json['reference']);
          expect(args['p_request_id'], isNotEmpty);
          result = {
            ...json,
            'status': 'cancelled_demo',
            'cancelledAt': '2030-01-01T00:00:00Z',
          };
        case 'profiles':
          expect(request.uri.queryParameters['id'], 'eq.$a');
          result = {'display_name': 'Nadia'};
        default:
          result = {};
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(result));
      await request.response.close();
    });
    SupabaseClient fixtureClient() => SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'fixture',
      postgrestOptions: const PostgrestClientOptions(retryEnabled: false),
    );
    final first = fixtureClient(), second = fixtureClient();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(() => server.close(force: true));
    await first.auth.signInWithPassword(
      email: 'one@example.test',
      password: 'fixture-only',
    );
    await second.auth.signInWithPassword(
      email: 'two@example.test',
      password: 'fixture-only',
    );
    final connected = ConnectedPayments(first, cache: cache),
        other = ConnectedPayments(second, cache: cache);
    expect((await ConnectedLibrary(first).profile()).name, 'Nadia');
    final history = await connected.history();
    expect(history.cached, false);
    expect(
      history.trips.single.category(DateTime.now()),
      TripCategory.cancelled,
    );
    expect(rowsRead, 1);
    final changed = await connected.cancel(
      json['id'],
      json['reference'],
      '24000000-0000-4000-8000-000000000001',
    );
    expect(changed.cancelled, true);
    expect(changed.cancelledAt, DateTime.utc(2030));
    await server.close(force: true);
    expect((await connected.history()).cached, true);
    expect((await connected.read(json['id']))!.id, json['id']);
    await expectLater(other.history(), throwsA(anything));
    await expectLater(other.read(json['id']), throwsA(anything));
  });
}
