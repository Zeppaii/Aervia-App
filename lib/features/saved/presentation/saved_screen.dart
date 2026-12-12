import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/feedback.dart';
import '../../booking/application/booking_controller.dart';
import '../../flight_search/data/flight_repository.dart';
import '../../flight_search/domain/flight.dart';
import '../../flight_search/domain/search_criteria.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../../home/application/airport_providers.dart';
import '../../profile/data/travel_library.dart';
import 'save_button.dart';

final currentSavedFlight = FutureProvider.autoDispose
    .family<ScheduledFlight?, SavedOption>((ref, item) async {
      if (!item.departure.isAfter(DateTime.now())) return null;
      final flights = await ref
          .watch(flightRepositoryProvider)
          .search((
            origin: item.origin,
            destination: item.destination,
            first: item.day,
            last: item.day,
            cabin: item.cabin,
          ))
          .timeout(const Duration(seconds: 12));
      return flights
          .where((f) => f.id == item.id && f.departure.isAfter(DateTime.now()))
          .firstOrNull;
    }, retry: (_, _) => null);

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedOptionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Penerbangan tersimpan'),
        actions: [
          IconButton(
            tooltip: 'Perbarui ketersediaan',
            onPressed: () {
              ref.invalidate(savedOptionsProvider);
              ref.invalidate(currentSavedFlight);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            key: const PageStorageKey('saved-feed'),
            padding: const EdgeInsets.all(16),
            children: [
              saved.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(savedOptionsProvider),
                  child: const Text('Muat ulang penerbangan'),
                ),
                data: (items) => DesignColumn(
                  gap: 16,
                  children: [
                    if (items.isEmpty) ...[
                      const SizedBox(height: 28),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Icon(Icons.favorite_border, size: 40),
                      ),
                      Text(
                        'Belum ada penerbangan tersimpan',
                        style: context.type.titleLarge,
                      ),
                      const Text(
                        'Ketuk ikon hati di hasil pencarian untuk menyimpan pilihan Anda.',
                      ),
                      FilledButton(
                        onPressed: () => context.go('/home'),
                        child: const Text('Cari penerbangan'),
                      ),
                    ],
                    for (final item in items)
                      _SavedTile(item, key: ValueKey(item.key)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedTile extends ConsumerStatefulWidget {
  const _SavedTile(this.item, {super.key});
  final SavedOption item;
  @override
  ConsumerState<_SavedTile> createState() => _SavedTileState();
}

class _SavedTileState extends ConsumerState<_SavedTile> {
  bool busy = false;
  Future<void> check(bool book) async {
    setState(() => busy = true);
    final key = currentSavedFlight(widget.item);
    try {
      final f = await ref.refresh(key.future);
      if (!mounted) return;
      if (f == null) {
        showFeedback(context, 'Penerbangan sudah tidak tersedia.');
        return;
      }
      if (!book) {
        final airports = await ref.read(airportsProvider.future);
        if (mounted) {
          await showFlightDetails(context, f, {
            for (final a in airports) a.code: a,
          });
        }
        return;
      }
      final criteria = SearchCriteria(
        origin: f.origin,
        destination: f.destination,
        departure: travelDay(f.departLocal),
        passengers: 1,
        cabin: f.cabin,
      );
      await ref
          .read(bookingProvider.notifier)
          .start(FlightSelection(criteria, f));
      if (mounted) await context.push('/booking/fare');
    } catch (_) {
      if (mounted) {
        showFeedback(context, 'Ketersediaan belum dapat diperiksa. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item, live = ref.watch(currentSavedFlight(i));
    return SurfaceCard(
      child: DesignColumn(
        gap: 8,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: RadarSurface(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i.airline} · ${i.number}',
                            style: context.type.labelLarge!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                        SaveButton(i, inverse: true),
                      ],
                    ),
                    Text(
                      '${i.origin}  →  ${i.destination}',
                      style: context.type.headlineMedium!.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Text(
            '${MaterialLocalizations.of(context).formatMediumDate(i.day)} · ${i.cabin.label}',
          ),
          live.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(currentSavedFlight(i)),
              child: const Text('Periksa ulang ketersediaan'),
            ),
            data: (f) => f == null
                ? const Text('Tidak tersedia untuk dipesan')
                : DesignColumn(
                    gap: 6,
                    children: [
                      Text(
                        '${wallTime(f.departLocal)} ${zoneName(f.originZone)} · Mulai ${rupiah(f.price)} / orang',
                        style: context.type.titleMedium,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: busy ? null : () => check(false),
                            child: const Text('Detail'),
                          ),
                          FilledButton(
                            onPressed: busy ? null : () => check(true),
                            child: const Text('Tarif sekali jalan · 1 orang'),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
