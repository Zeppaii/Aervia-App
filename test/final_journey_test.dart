import 'package:aervia/app/app.dart';
import 'package:aervia/core/design/fields.dart';
import 'package:aervia/features/booking/application/booking_controller.dart';
import 'package:aervia/features/flight_search/data/flight_repository.dart';
import 'package:aervia/features/flight_search/domain/search_criteria.dart';
import 'package:aervia/features/flight_search/domain/flight.dart';
import 'package:aervia/features/payment/data/payment_repository.dart';
import 'package:aervia/main.dart' show Bootstrap;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show tap, viewport;

void main() {
  testWidgets(
    'first launch to shared ticket and reopened booking after restart',
    (t) async {
      viewport(t);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      String? sharedText;
      const channel = MethodChannel('dev.aervia/itinerary');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'share');
        sharedText = call.arguments as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Future<void> open(String text) => tap(t, find.text(text).first);
      await t.pumpWidget(const Bootstrap());
      await t.pumpAndSettle();
      await open('Lanjut');
      await open('Lanjut');
      await open('Mulai');
      await open('Masuk ke demo lokal');
      final app = ProviderScope.containerOf(t.element(find.byType(AerviaApp)));
      final today = travelDay(DateTime.now());
      final day = shiftDay(today, 8 - today.weekday);
      await t.runAsync(
        () => app.read(flightRepositoryProvider).search((
          origin: 'CGK',
          destination: 'DPS',
          first: day,
          last: day,
          cabin: Cabin.economy,
        )),
      );
      t.widget<DateSelector>(find.byType(DateSelector).first).onChanged!(day);
      await t.pumpAndSettle();
      await open('Cari penerbangan');
      final next = shiftDay(day, 1);
      await open('${next.day}');
      await tap(t, find.widgetWithText(ActionChip, 'Filter'));
      await open('1 transit');
      await open('Terapkan filter');
      await open('Rekomendasi');
      await open('Termurah');
      await open('Detail');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await open('Pilih');
      await open('Pilih tarif');
      await open('Flex');
      await open('Lanjut');
      Future<void> type(String label, String value) async {
        final field = find.widgetWithText(TextFormField, label);
        await t.ensureVisible(field);
        await t.enterText(field, value);
      }

      await type('Nama lengkap sesuai identitas', 'Nadia Putri');
      t.widget<DateSelector>(find.byType(DateSelector)).onChanged!(
        DateTime(1994, 8, 12),
      );
      await t.pumpAndSettle();
      await type('Email kontak', 'qa@example.test');
      await type('Nomor telepon', '08123456789');
      await open('Lanjut');
      await tap(t, find.byKey(const ValueKey('seat-4A')));
      await open('Lanjut');
      await open('Tambah 10 kg');
      await open('Tinjau draf');
      final draft = app.read(bookingProvider)!;
      expect(draft.legs.single.seats[1]?.number, '4A');
      expect(draft.legs.single.bags, isNotEmpty);
      await open('Pilih pembayaran');
      await open('Virtual Account');
      await open('Mulai simulasi');
      await open('Lihat e-ticket');
      await open('Bagikan itinerari');
      final receipt = (await app
          .read(paymentRepositoryProvider)
          .read(draft.id))!;
      expect(receipt.total, draft.price.total);
      expect(sharedText, receipt.shareText);
      await open('Kembali ke beranda');
      await open('Perjalanan');
      await open('Lihat detail');
      expect(find.text(receipt.reference), findsWidgets);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await t.pumpWidget(const Bootstrap());
      await t.pumpAndSettle();
      await open('Masuk ke demo lokal');
      await open('Perjalanan');
      await open('Lihat detail');
      expect(find.text(receipt.reference), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );
}
