import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/cards.dart';
import '../../payment/data/payment_repository.dart';
import '../../booking/domain/booking_draft.dart';
import '../../../app/router/entry_state.dart';
import '../../payment/domain/receipt.dart';
import '../../payment/presentation/ticket_screen.dart';
import '../../flight_search/presentation/flight_ticket.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipt = ref.watch(ticketProvider(id));
    final dates = MaterialLocalizations.of(context);
    Widget content(BookingReceipt r) {
      final price = r.price;
      return DesignColumn(
        gap: 16,
        children: [
          Text(
            'DEMO BOOKING · ${r.category(DateTime.now()).label}',
            style: context.type.labelLarge?.copyWith(color: context.ink.info),
          ),
          SelectableText(r.reference, style: context.type.headlineSmall),
          FilledButton.icon(
            onPressed: () => context.push('/ticket/$id'),
            icon: const Icon(Icons.confirmation_number_outlined),
            label: const Text('Lihat e-ticket'),
          ),
          for (var n = 0; n < r.legs.length; n++)
            Builder(
              builder: (_) {
                final l = r.legs[n];
                return SurfaceCard(
                  child: DesignColumn(
                    gap: 10,
                    children: [
                      Text(
                        n == 0 ? 'Keberangkatan' : 'Kepulangan',
                        style: context.type.labelLarge?.copyWith(
                          color: context.ink.info,
                        ),
                      ),
                      Text(l.route, style: context.type.headlineSmall),
                      Text(
                        '${l.airline} · ${l.number} · ${l.cabin.label} ${l.family}',
                      ),
                      Text(
                        '${dates.formatFullDate(l.depart)} · ${wallTime(l.depart)} ${zoneName(l.originZone)}',
                      ),
                      Text(
                        'Tiba ${dates.formatMediumDate(l.arrive)} · ${wallTime(l.arrive)} ${zoneName(l.destinationZone)}',
                      ),
                      Text(
                        l.benefits.join(' · '),
                        style: context.type.bodySmall,
                      ),
                      const TicketPerforation(),
                      for (var i = 0; i < l.people.length; i++)
                        Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l.people[i].name),
                            subtitle: Text(
                              '${l.people[i].seat ?? 'Tanpa pilihan kursi'} · ${l.people[i].kg == 0 ? 'Tanpa bagasi tambahan' : '+${l.people[i].kg} kg'}',
                            ),
                            trailing: const Icon(
                              Icons.confirmation_number_outlined,
                            ),
                            onTap: () => context.push(
                              '/ticket/$id?segment=$n&passenger=$i',
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          const SectionHeader('Bukti pembayaran simulasi'),
          Text(
            '${PaymentMethod.values.where((m) => m.name == r.method).firstOrNull?.label ?? 'Simulasi'} · ${dates.formatFullDate(r.confirmed.toLocal())}',
          ),
          BookingSummaryCard(
            items: price == null
                ? [(label: 'Jumlah tercatat', amount: rupiah(r.total))]
                : [
                    (label: 'Tarif dasar', amount: rupiah(price.base)),
                    (label: 'Pajak & biaya', amount: rupiah(price.fees)),
                    (label: 'Pilihan kursi', amount: rupiah(price.seats)),
                    (label: 'Bagasi tambahan', amount: rupiah(price.bags)),
                  ],
            totalLabel: 'Total simulasi',
            total: rupiah(r.total),
          ),
          if (price == null)
            const Text(
              'Rincian biaya per komponen belum tercatat pada itinerari ini.',
            ),
          OutlinedButton.icon(
            onPressed: () => shareItinerary(context, r),
            icon: const Icon(itineraryIcon),
            label: const Text(itineraryAction),
          ),
          if (r.cancelledAt case final stamp?)
            Text(
              'Dibatalkan pada ${dates.formatFullDate(stamp.toLocal())} · ${wallTime(stamp.toLocal())}. Pembayaran simulasi tetap tercatat.',
            ),
          if (r.canCancel(DateTime.now()))
            TextButton.icon(
              onPressed: () async {
                final owner = ref.read(entryProvider).owner;
                final result = await showAerviaSheet<bool>(
                  context,
                  title: 'Pembatalan perjalanan',
                  builder: (_) => _Cancellation(r, owner),
                );
                if (context.mounted && result == true) {
                  context.go('/trips?category=cancelled');
                }
              },
              icon: const Icon(Icons.event_busy_outlined),
              label: const Text('Opsi pembatalan'),
            ),
          TextButton(
            onPressed: () => context.go('/trips'),
            child: const Text('Kembali ke Perjalanan'),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detail perjalanan')),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              receipt.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(ticketProvider(id)),
                  child: const Text('Muat ulang perjalanan'),
                ),
                data: (r) => r == null
                    ? const Text('Itinerari tidak tersedia.')
                    : content(r),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cancellation extends ConsumerStatefulWidget {
  const _Cancellation(this.ticket, this.owner);
  final BookingReceipt ticket;
  final String owner;
  @override
  ConsumerState<_Cancellation> createState() => _CancellationState();
}

class _CancellationState extends ConsumerState<_Cancellation> {
  late final String requestId = newDraftId();
  bool waiting = false;
  BookingReceipt? result;
  String? error;
  Future<void> submit() async {
    if (waiting || result != null) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final entry = container.read(entryProvider);
    if (entry.owner != widget.owner || !entry.admitted) return;
    setState(() {
      waiting = true;
      error = null;
    });
    try {
      final receipt = await container
          .read(paymentRepositoryProvider)
          .cancel(widget.ticket.id, widget.ticket.reference, requestId);
      if (!entry.admitted || entry.owner != widget.owner) return;
      container.invalidate(ticketProvider(receipt.id));
      container.invalidate(tripsProvider);
      container.invalidate(latestTicketProvider);
      if (mounted) setState(() => result = receipt);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is CheckoutProblem ? e.message : 'Status belum dapat dipastikan. Periksa koneksi lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.ticket, dates = MaterialLocalizations.of(context);
    return PopScope(
      canPop: !waiting,
      child: DesignColumn(
        gap: 16,
        children: [
          Text(r.reference, style: context.type.labelLarge),
          if (result != null) ...[
            const SectionHeader('Perjalanan dibatalkan'),
            const Text(
              'Semua e-ticket dalam pesanan ini sudah dibatalkan. Riwayat pembayaran simulasi tetap tersimpan.',
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lihat perjalanan dibatalkan'),
            ),
          ] else ...[
            for (final leg in r.legs)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(leg.route, style: context.type.titleLarge),
                  Text(
                    '${dates.formatMediumDate(leg.depart)} · ${wallTime(leg.depart)} ${zoneName(leg.originZone)}',
                  ),
                  Text('${leg.airline} · ${leg.number}'),
                ],
              ),
            Text('${r.legs.first.people.length} penumpang · Pemesanan demo'),
            const Text(
              'Semua penerbangan dan e-ticket dalam pesanan ini akan dibatalkan. Kursi akan tersedia kembali. Tidak ada pengembalian dana karena pembayaran merupakan simulasi.',
            ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  error!,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            FilledButton(
              onPressed: waiting ? null : submit,
              child: Text(waiting ? 'Membatalkan…' : 'Konfirmasi pembatalan'),
            ),
            OutlinedButton(
              onPressed: waiting ? null : () => Navigator.pop(context, false),
              child: const Text('Pertahankan perjalanan'),
            ),
          ],
        ],
      ),
    );
  }
}
