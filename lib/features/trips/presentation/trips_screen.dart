import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/layout.dart';

import '../../flight_search/presentation/flight_ticket.dart';
import '../../home/domain/airport.dart';
import '../../payment/data/payment_repository.dart';
import '../../payment/domain/receipt.dart';

String countdown(DateTime departure, DateTime now) {
  final remaining = departure.difference(now);
  if (remaining <= Duration.zero) return 'Sedang berlangsung';
  if (remaining.inDays > 0) {
    return 'Berangkat dalam ${remaining.inDays} hari ${remaining.inHours % 24} jam';
  }
  return remaining.inHours > 0
      ? 'Berangkat dalam ${remaining.inHours} jam ${remaining.inMinutes % 60} menit'
      : 'Berangkat dalam ${(remaining.inSeconds / 60).ceil()} menit';
}

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key, this.cancelled = false});
  final bool cancelled;
  @override
  ConsumerState<TripsScreen> createState() => _TripsState();
}

class _TripsState extends ConsumerState<TripsScreen> {
  late TripCategory category = widget.cancelled
      ? TripCategory.cancelled
      : TripCategory.upcoming;
  Timer? ticker;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) {
      ticker ??= Timer.periodic(
        const Duration(minutes: 1),
        (_) => setState(() {}),
      );
    } else {
      ticker?.cancel();
      ticker = null;
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(tripsProvider), now = DateTime.now().toUtc();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Itinerari perjalanan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang perjalanan',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(tripsProvider),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          child: history.when(
            loading: () => const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            ),
            error: (_, _) => ListTile(
              title: const Text('Perjalanan belum dapat dimuat'),
              trailing: IconButton(
                tooltip: 'Coba lagi',
                icon: const Icon(Icons.refresh),
                onPressed: () => ref.invalidate(tripsProvider),
              ),
            ),
            data: (h) {
              final rows =
                  h.trips.where((r) => r.category(now) == category).toList()
                    ..sort((a, b) {
                      if (category == TripCategory.upcoming) {
                        return a
                            .activeLeg(now)
                            .departureUtc
                            .compareTo(b.activeLeg(now).departureUtc);
                      }
                      return b.legs.last.arrivalUtc.compareTo(
                        a.legs.last.arrivalUtc,
                      );
                    });
              final header = DesignColumn(
                gap: 16,
                children: [
                  if (h.cached)
                    const Text('Menampilkan itinerari tersimpan saat offline.'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final c in TripCategory.values)
                        Semantics(
                          selected: c == category,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: c == category
                                      ? context.ink.info
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: TextButton(
                              onPressed: () => setState(() => category = c),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: c == category
                                    ? context.ink.info
                                    : context.ink.muted,
                              ),
                              child: Text(c.label),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: DesignColumn(
                        gap: 12,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Icon(
                              Icons.confirmation_number_outlined,
                              size: 40,
                              color: context.ink.info,
                            ),
                          ),
                          Text(switch (category) {
                            TripCategory.upcoming =>
                              'Belum ada perjalanan mendatang',
                            TripCategory.completed =>
                              'Belum ada perjalanan selesai',
                            TripCategory.cancelled =>
                              'Belum ada perjalanan dibatalkan',
                          }, style: context.type.titleLarge),
                          if (category == TripCategory.upcoming)
                            FilledButton(
                              onPressed: () => context.go('/home'),
                              child: const Text('Cari penerbangan'),
                            ),
                        ],
                      ),
                    ),
                ],
              );
              return ListView.separated(
                key: PageStorageKey('trips-feed-${category.name}'),
                padding: const EdgeInsets.all(16),
                itemCount: rows.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  if (index == 0) return header;
                  final r = rows[index - 1];
                  return TripCard(
                    r,
                    key: ValueKey(r.id),
                    now: now,
                    onTap: () => context.push('/trips/${r.id}'),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class TripCard extends StatelessWidget {
  const TripCard(
    this.receipt, {
    super.key,
    required this.now,
    required this.onTap,
  });
  final BookingReceipt receipt;
  final DateTime now;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final r = receipt,
        l = r.activeLeg(now),
        category = r.category(now),
        date = MaterialLocalizations.of(context).formatMediumDate(l.depart);
    final route = FlightLeg(
      origin: FlightStop(
        l.origin,
        Airport.domestic[l.origin]?.city ?? l.origin,
        '${wallTime(l.depart)} ${zoneName(l.originZone)}',
      ),
      destination: FlightStop(
        l.destination,
        Airport.domestic[l.destination]?.city ?? l.destination,
        '${wallTime(l.arrive)} ${zoneName(l.destinationZone)}',
      ),
      airline: l.airline,
      number: l.number,
      duration: elapsed(l.minutes),
      stops: '',
    );
    final seats = l.people.map((p) => p.seat).nonNulls.join(', ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: context.colors.surface,
        child: DesignColumn(
          gap: 0,
          children: [
            ColoredBox(
              color: context.ink.tint,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.airplane_ticket_outlined,
                      size: 20,
                      color: context.ink.info,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.airline, style: context.type.labelLarge),
                    ),
                    Text(l.number, style: context.type.labelLarge),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: RouteIndicator(route),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    category.label,
                    style: context.type.labelLarge!.copyWith(
                      color: context.ink.info,
                    ),
                  ),
                  if (category == TripCategory.upcoming)
                    Text(
                      countdown(l.departureUtc, now),
                      style: context.type.bodySmall,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: DesignColumn(
                gap: 5,
                children: [
                  Text(
                    '$date · ${r.legs.length == 2 ? 'Pulang-pergi' : 'Sekali jalan'}',
                    style: context.type.titleMedium,
                  ),
                  Text(
                    '${l.people.length} penumpang${seats.isEmpty ? '' : ' · Kursi $seats'}',
                  ),
                  Text(
                    'Demo · ${r.reference}',
                    style: context.type.labelMedium,
                  ),
                ],
              ),
            ),
            const TicketPerforation(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(rupiah(r.total), style: context.type.titleMedium),
                  TextButton(
                    onPressed: onTap,
                    child: const Text('Lihat detail'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
