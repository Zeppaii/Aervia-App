import 'dart:convert';
import 'dart:io';

import 'package:aervia/features/booking/data/booking_repository.dart';
import 'package:aervia/features/booking/domain/booking_draft.dart';
import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/features/payment/domain/receipt.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('connected booking loads fare components, availability and baggage and submits the typed draft', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    Map<String, dynamic>? saved;
    Map<String, dynamic>? confirmation;
    late Map<String, dynamic> receipt;
    final fare = {
      'id': 'flex',
      'family': 'Flex',
      'fare_idr': 1100000,
      'fees_idr': 75000,
      'benefits': ['Bagasi 15 kg'],
    };
    final calls = <Uri>[];
    server.listen((req) async {
      calls.add(req.uri);
      final body = await utf8.decoder.bind(req).join();
      late Object response;
      switch (req.uri.path.split('/').last) {
        case 'fare_options':
          response = [fare];
        case 'booking_cabin':
          response = [
            {
              'seat_number': '4A',
              'price_idr': 80000,
              'blocked': false,
              'occupied': false,
            },
            {
              'seat_number': '4B',
              'price_idr': 80000,
              'blocked': false,
              'occupied': true,
            },
          ];
        case 'baggage_options':
          response = [
            {'id': 'bag-10', 'kilograms': 10, 'price_idr': 150000},
          ];
        case 'save_booking_draft':
          saved = jsonDecode(body);
          response = saved!['p_id'];
        case 'confirm_demo_payment':
          confirmation = jsonDecode(body);
          response = {'succeeded': true, 'receipt': receipt};
        case 'payment_attempts':
          response = [
            {'receipt': receipt},
          ];
        case 'bookings':
          response = [
            {'id': receipt['id']},
          ];
        default:
          response = [];
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(response));
      await req.response.close();
    });
    final client = SupabaseClient('http://127.0.0.1:${server.port}', 'fixture');
    addTearDown(client.dispose);
    final repo = ConnectedBooking(client);
    final day = DateTime(2032, 3, 3);
    final f = ScheduledFlight(
      id: 'flight',
      code: 'AV',
      airline: 'Aervia Demo Air',
      number: 'AV207',
      origin: 'CGK',
      destination: 'DPS',
      departure: DateTime.utc(2032, 3, 3, 1),
      arrival: DateTime.utc(2032, 3, 3, 3),
      departLocal: DateTime.utc(2032, 3, 3, 8),
      arriveLocal: DateTime.utc(2032, 3, 3, 11),
      originZone: 'Asia/Jakarta',
      destinationZone: 'Asia/Makassar',
      stops: 0,
      cabin: Cabin.economy,
      fares: const [FlightFare('flex', 'Flex', 1175000, [])],
    );
    final inventory = await repo.inventory(f);
    expect(
      calls
          .singleWhere((u) => u.path.endsWith('/fare_options'))
          .queryParameters['flight_id'],
      'eq.flight',
    );
    expect(inventory.seats.last.available, isFalse);
    final d = BookingDraft(
      id: newDraftId(),
      email: 'demo@example.test',
      phone: '+628123456789',
      selection: FlightSelection(
        SearchCriteria(
          origin: 'CGK',
          destination: 'DPS',
          departure: day,
          passengers: 1,
          cabin: Cabin.economy,
        ),
        f,
      ),
      legs: [
        BookingLeg(
          f,
          inventory,
          inventory.fares.single,
          seats: {1: inventory.seats.first},
          bags: {1: inventory.bags.first},
        ),
      ],
      people: [Traveller(name: 'Demo Traveller', birth: DateTime(1990))],
    );
    await repo.save(d);
    expect(d.price.fees, 75000);
    expect(saved, d.submission);
    expect(saved!['p_expected'], 1405000);
    receipt = BookingReceipt.localSnapshot(d, 'AV-FIXTURE')
      ..['local'] = false
      ..['method'] = 'card';
    final payments = ConnectedPayments(client);
    final key = newDraftId();
    final issued = await payments.submit(d, (
      key: key,
      method: PaymentMethod.card,
      simulateSuccess: true,
    ));
    expect(confirmation, {
      'p_booking_id': d.id,
      'p_request_id': key,
      'p_method': 'card',
      'p_simulated_success': true,
      'p_expected_idr': 1405000,
      'p_revision': d.revision,
    });
    expect(issued!.local, isFalse);
    expect(issued.legs.single.people.single, (
      name: 'Demo Traveller',
      seat: '4A',
      kg: 10,
    ));
    expect((await payments.read(d.id))!.reference, 'AV-FIXTURE');
    expect(await payments.latest(), d.id);
  });
}
