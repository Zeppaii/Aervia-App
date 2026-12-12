import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'checkout_lock.dart'
    if (dart.library.js_interop) 'checkout_lock_web.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/travel_preferences.dart';
import '../../booking/domain/booking_draft.dart';
import '../domain/receipt.dart';

typedef PaymentRequest = ({
  String key,
  PaymentMethod method,
  bool simulateSuccess,
});

class CheckoutProblem implements Exception {
  const CheckoutProblem(this.message);
  final String message;
}

abstract interface class PaymentRepository {
  Future<BookingReceipt> cancel(String id, String reference, String requestId);
  Future<TripHistory> history();
  Future<BookingReceipt?> submit(BookingDraft draft, PaymentRequest request);
  Future<BookingReceipt?> read(String id);
  Future<String?> latest();
}

typedef TripHistory = ({List<BookingReceipt> trips, bool cached});
final tripsProvider = FutureProvider.autoDispose<TripHistory>(
  (ref) => ref.watch(paymentRepositoryProvider).history(),
  retry: (_, _) => null,
);

class LocalPayments implements PaymentRepository {
  LocalPayments(this.preferences);
  final Future<TravelPreferences> preferences;
  static const prefix = 'aervia.demo.checkout.v1.';
  static Future<void>? _writes;
  Future<T> _serialize<T>(Future<T> Function() action) {
    Future<T> perform() => withCheckoutLock(() async {
      if (kIsWeb) await (await preferences).store.reload();
      return action();
    });
    final previous = _writes;
    final result = previous == null
        ? Future.sync(perform)
        : previous.then((_) => perform());
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _writes = tail;
    tail.then((_) {
      if (identical(_writes, tail)) _writes = null;
    });
    return result;
  }

  Map<String, dynamic> _record(TravelPreferences p, String id) =>
      jsonDecode(p.store.getString('$prefix$id') ?? '{}')
          as Map<String, dynamic>;
  Iterable<BookingReceipt> _tickets(TravelPreferences p) sync* {
    for (final key in p.store.getKeys().where((k) => k.startsWith(prefix))) {
      final json = _record(p, key.substring(prefix.length))['receipt'];
      if (json != null) yield BookingReceipt.fromJson(json);
    }
  }

  Set<String> claimed(TravelPreferences p, String flight) => {
    for (final r in _tickets(p).where((r) => !r.cancelled))
      for (final l in r.legs.where((l) => l.flight == flight))
        for (final person in l.people) ?person.seat,
  };
  @override
  Future<TripHistory> history() async =>
      (trips: _tickets(await preferences).toList(), cached: false);
  @override
  Future<String?> latest() async {
    final tickets = _tickets(await preferences).toList()
      ..sort((a, b) => b.confirmed.compareTo(a.confirmed));
    return tickets.firstOrNull?.id;
  }

  @override
  Future<BookingReceipt?> read(String id) async {
    final ticket = _record(await preferences, id)['receipt'];
    return ticket == null ? null : BookingReceipt.fromJson(ticket);
  }

  @override
  Future<BookingReceipt?> submit(BookingDraft draft, PaymentRequest request) {
    return _serialize(() => _submit(draft, request));
  }

  @override
  Future<BookingReceipt> cancel(String id, String reference, String requestId) {
    return _serialize(() async {
      final prefs = await preferences;
      final row = _record(prefs, id);
      final json = row['receipt'] as Map<String, dynamic>?;
      if (json == null ||
          json['id'] != id ||
          json['reference'] != reference ||
          requestId.isEmpty) {
        throw const CheckoutProblem('Pesanan tidak ditemukan.');
      }
      final ticket = BookingReceipt.fromJson(json);
      if (ticket.cancelled && row['cancellationRequest'] == requestId) {
        return ticket;
      }
      if (ticket.cancelled) {
        throw const CheckoutProblem('Pesanan sudah dibatalkan.');
      }
      final now = DateTime.now().toUtc();
      if (!ticket.canCancel(now) ||
          (json['status'] != null && json['status'] != 'confirmed')) {
        throw const CheckoutProblem('Perjalanan ini tidak dapat dibatalkan.');
      }
      json['status'] = 'cancelled_demo';
      json['cancelledAt'] = now.toIso8601String();
      row['cancellationRequest'] = requestId;
      try {
        if (!await prefs.store.setString('$prefix$id', jsonEncode(row))) {
          throw StateError('Local persistence failed');
        }
      } catch (_) {
        await prefs.store.reload();
        rethrow;
      }
      return BookingReceipt.fromJson(json);
    });
  }

  Future<BookingReceipt?> _submit(BookingDraft d, PaymentRequest req) async {
    final p = await preferences;
    final row = _record(p, d.id);
    final attempts = Map<String, dynamic>.from(row['attempts'] ?? {});
    final previous = attempts[req.key];
    if (previous != null) {
      if (previous['method'] != req.method.name ||
          previous['total'] != d.price.total ||
          previous['success'] != req.simulateSuccess) {
        throw const CheckoutProblem('Permintaan percobaan berubah.');
      }
      return previous['success'] == true
          ? BookingReceipt.fromJson(row['receipt'])
          : null;
    }
    if (row['receipt'] != null) {
      throw const CheckoutProblem('Pemesanan ini sudah terkonfirmasi.');
    }
    if (d.step != BookingStep.review ||
        !d.detailsValid ||
        d.passengers.length != d.count ||
        d.legs.any((l) => !l.flight.departure.isAfter(DateTime.now()))) {
      throw const CheckoutProblem('Periksa kembali detail perjalanan.');
    }
    for (final leg in d.legs) {
      final taken = claimed(p, leg.flight.id);
      for (final seat in leg.seats.values) {
        if (!seat.available || !taken.add(seat.number)) {
          throw const CheckoutProblem(
            'Kursi sudah terisi. Pilih kursi lain di ringkasan.',
          );
        }
      }
    }
    attempts[req.key] = {
      'success': req.simulateSuccess,
      'total': d.price.total,
      'method': req.method.name,
    };
    Map<String, dynamic>? receipt;
    if (req.simulateSuccess) {
      final references = _tickets(p).map((r) => r.reference).toSet();
      String reference;
      do {
        reference = 'AV-L-${newDraftId().substring(0, 8).toUpperCase()}';
      } while (references.contains(reference));
      receipt = BookingReceipt.localSnapshot(d, reference)
        ..['method'] = req.method.name;
    }
    try {
      if (!await p.store.setString(
        '$prefix${d.id}',
        jsonEncode({'attempts': attempts, 'receipt': receipt}),
      )) {
        throw StateError('Local persistence failed');
      }
    } catch (_) {
      await p.store.reload();
      rethrow;
    }
    return receipt == null ? null : BookingReceipt.fromJson(receipt);
  }
}

class ConnectedPayments implements PaymentRepository {
  ConnectedPayments(this.client, {this.cache});
  final SupabaseClient client;
  final FlutterSecureStorage? cache;
  String? get owner => client.auth.currentSession?.isExpired == false
      ? client.auth.currentUser?.id
      : null;
  String _prefix(String user) => 'aervia.ticket.v1.$user.';
  @override
  Future<BookingReceipt> cancel(
    String id,
    String reference,
    String requestId,
  ) async {
    final user = owner;
    if (user == null) {
      throw const CheckoutProblem('Masuk kembali untuk membatalkan pesanan.');
    }
    try {
      final json = Map<String, dynamic>.from(
        await client
            .rpc(
              'cancel_demo_booking',
              params: {
                'p_booking_id': id,
                'p_reference': reference,
                'p_request_id': requestId,
              },
            )
            .timeout(const Duration(seconds: 18)),
      );
      if (owner != user) throw StateError('Session changed');
      final receipt = BookingReceipt.fromJson(json);
      if (receipt.id != id || !receipt.cancelled) {
        throw StateError('Invalid cancellation response');
      }
      await _remember(user, json);
      if (owner != user) throw StateError('Session changed');
      return receipt;
    } on PostgrestException catch (e) {
      throw CheckoutProblem(switch (e.message) {
        'Already cancelled' => 'Pesanan sudah dibatalkan.',
        'Flight has departed' => 'Penerbangan sudah berangkat.',
        'Booking unavailable' => 'Pesanan tidak ditemukan.',
        _ => 'Pembatalan belum berhasil. Periksa perjalanan dan coba lagi.',
      });
    }
  }

  bool _offline(Object error) =>
      error is SocketException ||
      error is ClientException ||
      error is TimeoutException;
  Future<void> _cacheWrites = Future.value();
  Future<void> _remember(String? user, Map<String, dynamic> json) {
    _cacheWrites = _cacheWrites.then((_) => _writeCache(user, json));
    return _cacheWrites;
  }

  Future<void> _writeCache(String? user, Map<String, dynamic> json) async {
    if (user == null || owner != user || cache == null) return;
    // Caching is best effort. The database has already committed the receipt.
    try {
      final key = '${_prefix(user)}${json['id']}';
      final previous = await cache!.read(key: key);
      if (previous != null &&
          jsonDecode(previous)['status'] == 'cancelled_demo' &&
          json['status'] != 'cancelled_demo') {
        return;
      }
      await cache!.write(key: key, value: jsonEncode(json));
    } catch (_) {}
  }

  @override
  Future<TripHistory> history() async {
    final user = owner;
    if (user == null) throw StateError('Session required');
    final trips = <BookingReceipt>[];
    try {
      for (var offset = 0; ; offset += 100) {
        final rows = await client
            .from('payment_attempts')
            .select('receipt,bookings!inner(status,cancelled_at,user_id)')
            .eq('bookings.user_id', user)
            .eq('succeeded', true)
            .order('booking_id')
            .range(offset, offset + 99)
            .timeout(const Duration(seconds: 12));
        if (owner != user) throw StateError('Session changed');
        for (final row in rows) {
          final json = {
            ...row['receipt'] as Map<String, dynamic>,
            'status': row['bookings']['status'],
            'cancelledAt': row['bookings']['cancelled_at'],
          };
          trips.add(BookingReceipt.fromJson(json));
          await _remember(user, json);
        }
        if (rows.length < 100) break;
      }
      if (owner != user) throw StateError('Session changed');
      return (trips: trips, cached: false);
    } catch (e) {
      if (!_offline(e) || cache == null || owner != user) rethrow;
      final data = await cache!.readAll();
      final cached = [
        for (final entry in data.entries.where(
          (e) => e.key.startsWith(_prefix(user)),
        ))
          BookingReceipt.fromJson(jsonDecode(entry.value)),
      ];
      if (cached.isEmpty || owner != user) rethrow;
      return (trips: cached, cached: true);
    }
  }

  @override
  Future<BookingReceipt?> submit(BookingDraft d, PaymentRequest r) async {
    final user = owner;
    try {
      final result = await client
          .rpc(
            'confirm_demo_payment',
            params: {
              'p_booking_id': d.id,
              'p_request_id': r.key,
              'p_expected_idr': d.price.total,
              'p_simulated_success': r.simulateSuccess,
              'p_method': r.method.name,
              'p_revision': d.revision,
            },
          )
          .timeout(const Duration(seconds: 18));
      final row = result is List ? result.single : result;
      if (owner != user) throw StateError('Session changed');
      if (row['succeeded'] == true) await _remember(user, row['receipt']);
      return row['succeeded'] == true
          ? BookingReceipt.fromJson(row['receipt'])
          : null;
    } on PostgrestException catch (e) {
      final message = switch (e.message) {
        'Seat unavailable' =>
          'Kursi sudah terisi. Pilih kursi lain di ringkasan.',
        'Price changed' || 'Draft changed' =>
          'Harga atau draf berubah. Perbarui pilihan di ringkasan.',
        'Invalid itinerary' => 'Penerbangan ini sudah tidak tersedia.',
        _ => null,
      };
      if (message != null) throw CheckoutProblem(message);
      rethrow;
    }
  }

  @override
  Future<BookingReceipt?> read(String id) async {
    final user = owner;
    try {
      final row = await client
          .from('payment_attempts')
          .select('receipt,bookings!inner(status,cancelled_at)')
          .eq('booking_id', id)
          .eq('succeeded', true)
          .maybeSingle()
          .timeout(const Duration(seconds: 12));
      if (owner != user) throw StateError('Session changed');
      if (row == null) return null;
      final json = {
        ...row['receipt'] as Map<String, dynamic>,
        'status': row['bookings']?['status'] ?? 'confirmed',
        'cancelledAt': row['bookings']?['cancelled_at'],
      };
      await _remember(user, json);
      return BookingReceipt.fromJson(json);
    } catch (e) {
      if (!_offline(e) || user == null || owner != user || cache == null) {
        rethrow;
      }
      final data = await cache!.read(key: '${_prefix(user)}$id');
      if (data == null || owner != user) rethrow;
      return BookingReceipt.fromJson(jsonDecode(data));
    }
  }

  @override
  Future<String?> latest() async {
    final row = await client
        .from('bookings')
        .select('id')
        .eq('status', 'confirmed')
        .order('confirmed_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row?['id'] as String?;
  }
}

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => LocalPayments(
    SharedPreferences.getInstance().then(TravelPreferences.new),
  ),
);
final latestTicketProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(paymentRepositoryProvider).latest(),
  retry: (_, _) => null,
);
final ticketProvider = FutureProvider.autoDispose
    .family<BookingReceipt?, String>(
      (ref, id) => ref.watch(paymentRepositoryProvider).read(id),
      retry: (_, _) => null,
    );
