import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../application/booking_controller.dart';
import '../domain/booking_draft.dart';
import 'cabin_map.dart';
import 'passenger_form.dart';
import '../../payment/presentation/payment_screen.dart';

class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key});
  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  int segment = 0, passenger = 0;
  final personAnchors = List.generate(9, (_) => GlobalKey());
  final emailAnchor = GlobalKey(), phoneAnchor = GlobalKey();
  bool errors = false, busy = false;
  String? saveError;
  void sync(BookingStep step) {
    setState(() {
      segment = 0;
      passenger = 0;
      errors = false;
      saveError = null;
    });
    if (GoRouter.maybeOf(context) != null) context.replace(step.path);
  }

  void navigate(BookingStep step) {
    if (ref.read(bookingProvider.notifier).move(step)) sync(step);
  }

  void back(BookingDraft d) {
    if (busy) return;
    if (d.step == BookingStep.fare) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        context.go('/home');
      }
    } else {
      navigate(BookingStep.values[d.step.index - 1]);
    }
  }

  Future<void> next(BookingDraft d) async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (d.step == BookingStep.passengers && !d.detailsValid) {
      final invalid = d.passengers.toList().indexWhere((p) => !p.valid);
      setState(() {
        errors = true;
        if (invalid >= 0) passenger = invalid;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final field =
            (invalid >= 0
                    ? personAnchors[invalid]
                    : !d.emailValid
                    ? emailAnchor
                    : phoneAnchor)
                .currentContext;
        if (field != null && field.mounted) {
          Scrollable.ensureVisible(
            field,
            duration: Motion.of(field, Motion.enter),
          );
        }
      });
      return;
    }
    if (d.step != BookingStep.baggage) {
      navigate(BookingStep.values[d.step.index + 1]);
      return;
    }
    setState(() {
      busy = true;
      saveError = null;
    });
    try {
      final saved = await ref.read(bookingProvider.notifier).review();
      if (mounted && saved) sync(BookingStep.review);
    } catch (_) {
      if (mounted) {
        setState(
          () => saveError = 'Draf belum tersimpan. Coba lagi atau perbarui ketersediaan kursi dan tarif.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> refresh(BookingDraft d) async {
    setState(() => busy = true);
    try {
      await ref.read(bookingProvider.notifier).start(d.selection);
      if (mounted) sync(BookingStep.fare);
    } catch (_) {
      if (mounted) showFeedback(context, 'Katalog belum dapat dimuat.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    if (d == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pemesanan')),
        body: SafeArea(
          child: ContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const StateMessage(
                  title: 'Pilih penerbangan dahulu',
                  detail: 'Mulai pencarian untuk membuat draf perjalanan.',
                ),
                OutlinedButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Kembali ke beranda'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final c = ref.read(bookingProvider.notifier),
        leg = d.legs[segment.clamp(0, d.legs.length - 1)],
        step = d.step;
    final seat = leg.seats[passenger + 1];
    final label = switch (step) {
      BookingStep.fare => 'Pilih tarif',
      BookingStep.passengers => 'Data penumpang',
      BookingStep.seats => 'Pilih kursi',
      BookingStep.baggage => 'Bagasi perjalanan',
      BookingStep.review => 'Ringkasan pemesanan',
    };
    return PopScope<Object?>(
      canPop: step == BookingStep.fare && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && step != BookingStep.fare) back(d);
      },
      child: Scaffold(
        appBar: AppBar(
          flexibleSpace: const RadarSurface(child: SizedBox.expand()),
          backgroundColor: Aviation.navy,
          foregroundColor: Aviation.white,
          title: Text(
            MediaQuery.sizeOf(context).width /
                        MediaQuery.textScalerOf(context).scale(1) <
                    240
                ? step.label
                : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: busy ? null : () => back(d),
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: ContentWidth(
            child: AbsorbPointer(
              absorbing: busy,
              child: ListView(
                key: ValueKey(step),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  JourneyProgress(
                    step: step.index + 1,
                    total: BookingStep.values.length,
                    label: step.label,
                  ),
                  const SizedBox(height: 16),
                  Reveal(
                    child: DesignColumn(
                      children: [
                        if (step != BookingStep.passengers &&
                            step != BookingStep.review) ...[
                          if (d.legs.length > 1)
                            Wrap(
                              spacing: 8,
                              children: [
                                for (var i = 0; i < d.legs.length; i++)
                                  OptionChip(
                                    i == 0 ? 'Pergi' : 'Pulang',
                                    selected: segment == i,
                                    onSelected: (_) =>
                                        setState(() => segment = i),
                                  ),
                              ],
                            ),
                          _RouteStrip(leg: leg, count: d.count),
                        ],
                        if (step == BookingStep.fare) ...[
                          const SectionHeader('Tarif per penumpang'),
                          for (final f in leg.inventory.fares)
                            FareOptionCard(
                              title: f.family,
                              price: rupiah(f.total),
                              benefit: f.benefits.join(' · '),
                              selected: leg.fare.id == f.id,
                              onTap: () => c.fare(segment, f.id),
                            ),
                        ],
                        if (step == BookingStep.passengers)
                          PassengerForm(
                            personAnchors: personAnchors,
                            emailAnchor: emailAnchor,
                            phoneAnchor: phoneAnchor,
                            draft: d,
                            errors: errors,
                            active: passenger,
                            onActive: (i) => setState(() => passenger = i),
                          ),
                        if (step == BookingStep.seats ||
                            step == BookingStep.baggage) ...[
                          if (d.count > 1)
                            Wrap(
                              spacing: 8,
                              children: [
                                for (var i = 0; i < d.count; i++)
                                  OptionChip(
                                    'P${i + 1}',
                                    selected: passenger == i,
                                    onSelected: (_) =>
                                        setState(() => passenger = i),
                                  ),
                              ],
                            ),
                          Text(
                            'Penumpang ${passenger + 1} · ${d.people[passenger].name}',
                            style: context.type.titleMedium,
                          ),
                        ],
                        if (step == BookingStep.seats) ...[
                          Text(
                            'Denah demo · pilihan kursi opsional',
                            style: context.type.bodySmall,
                          ),
                          CabinMap(
                            leg: leg,
                            passenger: passenger + 1,
                            onSelect: (n) => c.seat(segment, passenger + 1, n),
                          ),
                        ],
                        if (step == BookingStep.baggage) ...[
                          Text(
                            'Termasuk dalam ${leg.fare.family}',
                            style: context.type.titleMedium,
                          ),
                          for (final benefit in leg.fare.benefits)
                            Text(benefit),
                          const SectionHeader('Bagasi tambahan'),
                          if (leg.inventory.bags.isEmpty)
                            const Text(
                              'Tambahan bagasi belum tersedia untuk segmen ini.',
                            ),
                          FareOptionCard(
                            title: 'Tanpa tambahan',
                            price: rupiah(0),
                            benefit: 'Gunakan jatah tarif',
                            selected: leg.bags[passenger + 1] == null,
                            onTap: () => c.bag(segment, passenger + 1, null),
                          ),
                          for (final b in leg.inventory.bags)
                            FareOptionCard(
                              title: 'Tambah ${b.kg} kg',
                              price: rupiah(b.price),
                              benefit: 'Per penumpang · segmen ini',
                              selected: leg.bags[passenger + 1]?.id == b.id,
                              onTap: () => c.bag(segment, passenger + 1, b.id),
                            ),
                        ],
                        if (saveError != null) ...[
                          Text(
                            saveError!,
                            style: TextStyle(color: context.colors.error),
                          ),
                          OutlinedButton(
                            onPressed: () => refresh(d),
                            child: const Text('Perbarui pilihan'),
                          ),
                        ],
                        if (step == BookingStep.review)
                          _Review(draft: d, onEdit: navigate),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ContentWidth(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    border: Border(top: BorderSide(color: context.ink.line)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final isSeat = step == BookingStep.seats;
                        final info = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isSeat
                                  ? 'P${passenger + 1} · ${seat?.number ?? 'Tanpa kursi'}'
                                  : 'Total draf · IDR',
                              style: context.type.labelMedium,
                            ),
                            Text(
                              isSeat && seat != null
                                  ? '${seat.position} · ${rupiah(seat.price)}'
                                  : rupiah(isSeat ? 0 : d.price.total),
                              style: context.type.titleMedium,
                            ),
                          ],
                        );
                        if (step == BookingStep.review) {
                          return Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            children: [
                              info,
                              FilledButton(
                                onPressed: () => PaymentScreen.open(context),
                                child: const Text('Pilih pembayaran'),
                              ),
                            ],
                          );
                        }
                        final action = FilledButton(
                          onPressed: busy ? null : () => next(d),
                          child: Text(
                            busy
                                ? 'Menyimpan…'
                                : step == BookingStep.baggage
                                ? 'Tinjau draf'
                                : 'Lanjut',
                          ),
                        );
                        return SizedBox(
                          width: box.maxWidth,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              if (isSeat && d.count > 1)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                  ),
                                  icon: const Icon(Icons.swap_horiz, size: 18),
                                  label: info,
                                  onPressed: () async {
                                    final picked = await showAerviaSheet<int>(
                                      context,
                                      title: 'Pilih penumpang',
                                      builder: (sheet) => DesignColumn(
                                        children: [
                                          for (var i = 0; i < d.count; i++)
                                            ListTile(
                                              title: Text(d.people[i].name),
                                              subtitle: Text(
                                                leg.seats[i + 1]?.number ??
                                                    'Tanpa kursi',
                                              ),
                                              selected: i == passenger,
                                              onTap: () =>
                                                  Navigator.pop(sheet, i),
                                            ),
                                        ],
                                      ),
                                    );
                                    if (mounted && picked != null) {
                                      setState(() => passenger = picked);
                                    }
                                  },
                                )
                              else
                                info,
                              action,
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteStrip extends StatelessWidget {
  const _RouteStrip({required this.leg, required this.count});
  final BookingLeg leg;
  final int count;
  @override
  Widget build(BuildContext context) {
    final f = leg.flight;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: RadarSurface(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: DesignColumn(
            gap: 6,
            children: [
              Text(
                '${f.airline} · ${f.number}',
                style: context.type.labelMedium!.copyWith(color: Aviation.sky),
              ),
              Text(
                '${f.origin}  →  ${f.destination}',
                style: context.type.headlineSmall!.copyWith(
                  color: Aviation.white,
                ),
              ),
              Text(
                '${MaterialLocalizations.of(context).formatMediumDate(f.departLocal)} · ${f.cabin.label} · $count penumpang',
                style: context.type.bodySmall!.copyWith(color: Aviation.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({required this.draft, required this.onEdit});
  final BookingDraft draft;
  final ValueChanged<BookingStep> onEdit;
  @override
  Widget build(BuildContext context) {
    final d = draft, p = d.price;
    return DesignColumn(
      children: [
        const SectionHeader('Perjalanan Anda'),
        for (final l in d.legs)
          DesignColumn(
            gap: 8,
            children: [
              _RouteStrip(leg: l, count: d.count),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Detail penerbangan'),
                children: [
                  ListTile(
                    title: Text(
                      '${l.flight.origin} · ${wallTime(l.flight.departLocal)} ${zoneName(l.flight.originZone)}',
                    ),
                    subtitle: Text(
                      MaterialLocalizations.of(context)
                          .formatFullDate(l.flight.departLocal),
                    ),
                  ),
                  ListTile(
                    title: Text(
                      '${l.flight.destination} · ${wallTime(l.flight.arriveLocal)} ${zoneName(l.flight.destinationZone)}',
                    ),
                    subtitle: Text(
                      MaterialLocalizations.of(context)
                          .formatFullDate(l.flight.arriveLocal),
                    ),
                  ),
                  for (final benefit in l.fare.benefits)
                    ListTile(title: Text(benefit)),
                ],
              ),
              Text(
                '${l.fare.family} · ${rupiah(l.fare.total)} / orang',
                style: context.type.titleMedium,
              ),
              for (var i = 0; i < d.count; i++)
                Text(
                  '${d.people[i].name} · ${l.seats[i + 1]?.number ?? 'Tanpa kursi'} · ${l.bags[i + 1] == null ? 'Tanpa bagasi tambahan' : '+${l.bags[i + 1]!.kg} kg'}',
                ),
            ],
          ),
        SectionHeader(
          'Penumpang',
          action: TextButton(
            onPressed: () => onEdit(BookingStep.passengers),
            child: const Text('Ubah'),
          ),
        ),
        ExpansionTile(
          title: Text('${d.count} penumpang · Detail kontak'),
          children: [
            for (final person in d.passengers)
              Text(
                '${person.name} · ${person.typeAt(d.selection.criteria.departure)} · ${MaterialLocalizations.of(context).formatCompactDate(person.birth!)}',
              ),
            Text('${d.email}\n${d.normalizedPhone}'),
          ],
        ),
        BookingSummaryCard(
          items: [
            (label: 'Tarif dasar', amount: rupiah(p.base)),
            (label: 'Pajak & biaya', amount: rupiah(p.fees)),
            (label: 'Pilihan kursi', amount: rupiah(p.seats)),
            (label: 'Bagasi tambahan', amount: rupiah(p.bags)),
          ],
          totalLabel: 'Total draf',
          total: rupiah(p.total),
        ),
        const Text(
          'Draf demo siap ditinjau. Harga dan ketersediaan kursi diperiksa kembali saat konfirmasi.',
        ),
      ],
    );
  }
}
