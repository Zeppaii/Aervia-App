import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../home/application/airport_providers.dart';
import '../../home/domain/airport.dart';
import '../../booking/application/booking_controller.dart';
import '../../booking/presentation/booking_screen.dart';
import '../data/flight_repository.dart';
import '../domain/flight.dart';
import '../domain/search_criteria.dart';
import 'flight_dates.dart';
import 'flight_filters.dart';
import 'flight_ticket.dart';

class FlightResults extends StatelessWidget {
  const FlightResults(this.criteria, {super.key});
  final SearchCriteria? criteria;
  @override
  Widget build(BuildContext context) {
    final c = criteria;
    if (c == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Penerbangan')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: DesignColumn(
              children: [
                const StateMessage(
                  title: 'Pencarian tidak valid',
                  detail:
                      'Periksa bandara, tanggal, kabin, dan jumlah penumpang.',
                ),
                OutlinedButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Ubah pencarian'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return _Results(key: ValueKey(c.uri.toString()), initial: c);
  }
}

class _Results extends ConsumerStatefulWidget {
  const _Results({super.key, required this.initial});
  final SearchCriteria initial;
  @override
  ConsumerState<_Results> createState() => _ResultsState();
}

class _ResultsState extends ConsumerState<_Results> {
  late DateTime depart = widget.initial.departure;
  late DateTime? back = widget.initial.returnDate;
  late DateTime anchor = depart;
  bool returning = false;
  ScheduledFlight? outbound, inbound;
  FlightOrder order = FlightOrder.recommended;
  FlightFilters filters = const FlightFilters();
  final scroll = ScrollController();
  DateTime get date => returning ? back! : depart;
  SearchCriteria get criteria => SearchCriteria(
    origin: widget.initial.origin,
    destination: widget.initial.destination,
    departure: depart,
    returnDate: back,
    passengers: widget.initial.passengers,
    cabin: widget.initial.cabin,
  );
  DateTime get minimum => returning ? depart : travelDay(DateTime.now());
  DateTime? get maximum => returning ? null : back;
  FlightQuery get query {
    final c = widget.initial;
    var first = shiftDay(anchor, -2);
    if (first.isBefore(minimum)) first = minimum;
    var last = shiftDay(first, 6);
    if (maximum != null && last.isAfter(maximum!)) last = maximum!;
    return (
      origin: returning ? c.destination : c.origin,
      destination: returning ? c.origin : c.destination,
      first: first,
      last: last,
      cabin: c.cabin,
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void top() {
    if (!scroll.hasClients) return;
    final duration = Motion.of(context, Motion.enter);
    if (duration == Duration.zero) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(0, duration: duration, curve: Motion.settle);
    }
  }

  void edit() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(criteria);
    } else {
      context.go(criteria.uri.replace(path: '/home').toString());
    }
  }

  void changeDay(DateTime next) {
    if (next == date) return;
    final window = query;
    setState(() {
      if (next.isBefore(window.first) || next.isAfter(window.last)) {
        anchor = next;
      }
      if (returning) {
        back = next;
        inbound = null;
      } else {
        depart = next;
        outbound = null;
        inbound = null;
      }
    });
  }

  Future<void> calendar() async {
    final defaultLast = shiftDay(minimum, 730);
    final next = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: minimum,
      lastDate: maximum ?? (date.isAfter(defaultLast) ? date : defaultLast),
    );
    if (mounted && next != null) changeDay(next);
  }

  void leg(bool next) {
    if (returning == next) return;
    setState(() {
      returning = next;
      anchor = date;
    });
    top();
  }

  bool openingBooking = false;
  Future<void> select(ScheduledFlight f) async {
    if (openingBooking) return;
    HapticFeedback.selectionClick();
    if (returning) {
      if (outbound == null || !f.canFollow(outbound!)) return;
      setState(() => inbound = f);
    } else {
      setState(() {
        outbound = f;
        if (inbound != null && !inbound!.canFollow(f)) inbound = null;
      });
      if (back != null) {
        leg(true);
        return;
      }
    }
    final selection = FlightSelection(criteria, outbound!, inbound);
    if (await showSelection(context, selection) != true || !mounted) return;
    setState(() => openingBooking = true);
    try {
      await ref.read(bookingProvider.notifier).start(selection);
      if (!mounted || ref.read(bookingProvider) == null) return;
      if (GoRouter.maybeOf(context) != null) {
        await context.push('/booking/fare');
      } else {
        final container = ProviderScope.containerOf(context);
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => UncontrolledProviderScope(
              container: container,
              child: const BookingScreen(),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        showFeedback(
          context,
          'Pilihan tarif belum dapat dimuat. Pilih lagi untuk mencoba kembali.',
        );
      }
    } finally {
      if (mounted) setState(() => openingBooking = false);
    }
  }

  Future<void> filter(List<ScheduledFlight> flights) async {
    final carriers = {for (final f in flights) f.code: f.airline};
    for (final code in filters.airlines) {
      carriers.putIfAbsent(code, () => code);
    }
    final next = await editFilters(context, filters, carriers);
    if (mounted && next != null) setState(() => filters = next);
  }

  Future<void> sort() async {
    final next = await showAerviaSheet<FlightOrder>(
      context,
      title: 'Urutkan penerbangan',
      builder: (sheet) => DesignColumn(
        gap: 4,
        children: [
          for (final o in FlightOrder.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(o.label),
              selected: o == order,
              trailing: o == order ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(sheet, o),
            ),
        ],
      ),
    );
    if (mounted && next != null) setState(() => order = next);
  }

  @override
  Widget build(BuildContext context) {
    final q = query,
        catalogue = ref.watch(airportsProvider),
        results = ref.watch(flightWindowProvider(q));
    final airports = {
      for (final a in catalogue.asData?.value ?? <Airport>[]) a.code: a,
    };
    final local = MaterialLocalizations.of(context);
    final header = RadarSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: DesignColumn(
          gap: 8,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  'Penerbangan',
                  style: context.type.titleMedium!.copyWith(
                    color: Aviation.white,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Aviation.sky),
                  onPressed: edit,
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Ubah pencarian'),
                ),
              ],
            ),
            Text(
              '${q.origin}  →  ${q.destination}',
              style: context.type.headlineMedium!.copyWith(
                color: Aviation.white,
              ),
            ),
            Text(
              [
                airports[q.origin]?.city,
                airports[q.destination]?.city,
              ].nonNulls.join(' → '),
              style: context.type.bodyMedium!.copyWith(color: Aviation.sky),
            ),
            Text(
              [
                local.formatMediumDate(depart),
                if (back != null) 'Pulang ${local.formatMediumDate(back!)}',
                '${criteria.passengers} penumpang',
                criteria.cabin.label,
              ].join(' · '),
              style: context.type.bodySmall!.copyWith(color: Aviation.white),
            ),
          ],
        ),
      ),
    );
    final body = <Widget>[];
    if (back != null) {
      body.add(
        Wrap(
          spacing: 8,
          children: [
            OptionChip(
              'Pergi',
              selected: !returning,
              onSelected: (_) => leg(false),
            ),
            OptionChip(
              'Pulang',
              selected: returning,
              onSelected: outbound == null ? null : (_) => leg(true),
            ),
          ],
        ),
      );
    }
    if (returning && outbound != null) {
      body.add(
        Text(
          'Pergi · ${outbound!.number} · ${wallTime(outbound!.departLocal)} · ${rupiah(outbound!.price)}',
          style: context.type.labelLarge,
        ),
      );
    }
    body.add(
      Row(
        children: [
          Expanded(
            child: Text(
              returning ? 'Tanggal pulang' : 'Tanggal berangkat',
              style: context.type.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Pilih tanggal lain',
            onPressed: calendar,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
    );
    if (catalogue.hasError || results.hasError) {
      final timed = results.error is TimeoutException;
      body.add(
        StateMessage(
          title: timed
              ? 'Pencarian melewati batas waktu'
              : 'Jadwal belum dapat dimuat',
          detail: 'Periksa koneksi lalu coba lagi.',
          error: true,
          onRetry: () {
            ref.invalidate(airportsProvider);
            ref.invalidate(flightWindowProvider(q));
          },
        ),
      );
    } else if (catalogue.isLoading || results.isLoading) {
      body.addAll([
        const LoadingSkeleton(height: 76, label: 'Memuat tanggal'),
        const LoadingSkeleton(height: 180, label: 'Memuat penerbangan'),
      ]);
    } else if (!airports.containsKey(q.origin) ||
        !airports.containsKey(q.destination)) {
      body.add(
        const StateMessage(
          title: 'Bandara tidak tersedia',
          detail: 'Ubah pencarian dan pilih bandara dari katalog.',
        ),
      );
    } else {
      final eligible = results.requireValue
          .where((f) => !returning || f.canFollow(outbound!))
          .toList();
      final daily = eligible.where((f) => f.onDay(date));
      final matches = orderedFlights(daily, filters, order);
      body.addAll([
        FlightDates(
          query: q,
          selected: date,
          flights: eligible,
          onSelect: changeDay,
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              '${matches.length} penerbangan',
              style: context.type.titleMedium,
            ),
            Text(
              'Inventaris demo',
              style: context.type.bodySmall!.copyWith(color: context.ink.muted),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ActionChip(
              avatar: const Icon(Icons.sort, size: 18),
              label: AnimatedSwitcher(
                duration: Motion.of(context, Motion.selection),
                child: Text(order.label, key: ValueKey(order)),
              ),
              onPressed: sort,
            ),
            ActionChip(
              avatar: const Icon(Icons.tune, size: 18),
              label: Text(
                filters.count == 0 ? 'Filter' : 'Filter (${filters.count})',
              ),
              onPressed: () => filter(eligible),
            ),
          ],
        ),
        if (matches.isEmpty) ...[
          StateMessage(
            title: daily.isEmpty
                ? 'Belum ada penerbangan'
                : 'Tidak ada hasil yang cocok',
            detail: daily.isEmpty
                ? 'Pilih tanggal lain untuk melihat jadwal demo.'
                : 'Ubah filter untuk melihat lebih banyak penerbangan.',
          ),
          OutlinedButton(
            onPressed: daily.isEmpty
                ? calendar
                : () => setState(() => filters = const FlightFilters()),
            child: Text(daily.isEmpty ? 'Ganti tanggal' : 'Hapus filter'),
          ),
        ],
        for (final f in matches)
          Reveal(
            key: ValueKey(f.id),
            child: FlightTicket(
              flight: f,
              airports: airports,
              selected: f.id == (returning ? inbound : outbound)?.id,
              onSelect: () => select(f),
            ),
          ),
      ]);
    }
    return PopScope<SearchCriteria>(
      canPop: !returning,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && returning) leg(false);
      },
      child: Scaffold(
        bottomNavigationBar: openingBooking
            ? const LinearProgressIndicator(semanticsLabel: 'Memuat tarif')
            : null,
        body: SafeArea(
          child: ContentWidth(
            child: ListView(
              controller: scroll,
              children: [
                header,
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: DesignColumn(gap: 12, children: body),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
