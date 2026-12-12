import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/entry_state.dart';
import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/buttons.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/destination_landscape.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/fields.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../flight_search/domain/search_criteria.dart';
import '../../flight_search/data/search_history.dart';
import '../application/airport_providers.dart';
import '../domain/airport.dart';
import 'airport_picker.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    this.initial,
    this.exploreTo,
    this.exploreFrom,
    this.selection,
  });
  final String? exploreTo, exploreFrom, selection;
  final SearchCriteria? initial;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(entryProvider);
    final airports = ref.watch(airportsProvider);
    final name = entry.account?.displayName?.split(RegExp(r'\s+')).firstOrNull;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: ListView(
            key: const PageStorageKey('home-feed'),
            children: [
              DestinationLandscape(
                height: null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 20, 36),
                  child: DesignColumn(
                    gap: 24,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Aervia',
                              style: context.type.titleLarge!.copyWith(
                                color: Aviation.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.2,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Notifikasi',
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              color: Aviation.white,
                            ),
                            onPressed: () => showAerviaSheet<void>(
                              context,
                              title: 'Notifikasi',
                              builder: (_) => const StateMessage(
                                title: 'Belum ada notifikasi',
                                detail:
                                    'Pembaruan perjalanan akan tampil di sini.',
                              ),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name == null ? 'Selamat datang' : 'Halo, $name',
                            style: context.type.bodyMedium!.copyWith(
                              color: Aviation.sky,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Mau terbang ke mana?',
                            style: context.type.headlineMedium!.copyWith(
                              color: Aviation.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              airports.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: LoadingSkeleton(height: 150, label: 'Memuat bandara'),
                ),
                error: (_, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: StateMessage(
                    title: 'Bandara belum dapat dimuat',
                    error: true,
                    onRetry: () => ref.invalidate(airportsProvider),
                  ),
                ),
                data: (items) => items.length < 2
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: StateMessage(
                          title: 'Rute belum tersedia',
                          detail: 'Katalog memerlukan dua bandara.',
                        ),
                      )
                    : _HomeContent(
                        key: ValueKey(entry.owner),
                        exploreTo: exploreTo,
                        exploreFrom: exploreFrom,
                        selection: selection,
                        airports: items,
                        initial: initial,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeContent extends ConsumerStatefulWidget {
  const _HomeContent({
    super.key,
    required this.airports,
    this.initial,
    this.exploreTo,
    this.exploreFrom,
    this.selection,
  });
  final String? exploreTo, exploreFrom, selection;
  final SearchCriteria? initial;
  final List<Airport> airports;
  @override
  ConsumerState<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends ConsumerState<_HomeContent> {
  late Airport origin, destination;
  DateTime? departure, back;
  bool round = false, saving = false;
  int pax = 1, swaps = 0;
  Cabin cabin = Cabin.economy;
  String? error;
  List<Airport> get airports => widget.airports;
  @override
  void initState() {
    super.initState();
    origin = airports.firstWhere(
      (a) => a.code == 'CGK',
      orElse: () => airports.first,
    );
    destination = airports.firstWhere(
      (a) => a.code == 'DPS' && a.code != origin.code,
      orElse: () => airports.firstWhere((a) => a.code != origin.code),
    );
    if (widget.initial case final criteria?) restore(criteria);
    applyDestination();
  }

  @override
  void didUpdateWidget(_HomeContent old) {
    super.didUpdateWidget(old);
    if (widget.initial != null && widget.initial!.uri != old.initial?.uri) {
      restore(widget.initial!);
    }
    if (widget.selection != old.selection) applyDestination();
  }

  void applyDestination() {
    final to = airports.where((a) => a.code == widget.exploreTo).firstOrNull;
    if (to == null) return;
    final from = airports
        .where((a) => a.code == widget.exploreFrom && a.code != to.code)
        .firstOrNull;
    origin =
        from ??
        (origin.code == to.code
            ? airports.firstWhere((a) => a.code != to.code)
            : origin);
    destination = to;
    error = null;
  }

  void restore(SearchCriteria criteria) {
    final from = airports.where((a) => a.code == criteria.origin).firstOrNull;
    final to = airports
        .where((a) => a.code == criteria.destination)
        .firstOrNull;
    if (from == null || to == null) return;
    origin = from;
    destination = to;
    departure = criteria.departure;
    back = criteria.returnDate;
    round = back != null;
    pax = criteria.passengers;
    cabin = criteria.cabin;
    error = null;
  }

  Future<void> choose(bool from) async {
    final selected = await pickAirport(
      context,
      airports: airports,
      title: from ? 'Bandara asal' : 'Bandara tujuan',
      excluded: from ? destination.code : origin.code,
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (from) {
        origin = selected;
      } else {
        destination = selected;
      }
      error = null;
    });
  }

  Future<void> search() async {
    if (saving) return;
    final d = departure;
    if (d == null || (round && back == null)) {
      setState(
        () => error = d == null
            ? 'Pilih tanggal keberangkatan.'
            : 'Pilih tanggal pulang.',
      );
      return;
    }
    final criteria = SearchCriteria(
      origin: origin.code,
      destination: destination.code,
      departure: d,
      returnDate: round ? back : null,
      passengers: pax,
      cabin: cabin,
    );
    final invalid = criteria.validate(DateTime.now());
    if (invalid != null) {
      setState(() => error = invalid);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final entry = ref.read(entryProvider);
    bool saved;
    try {
      await ref.read(searchHistoryProvider).save(entry.owner, criteria);
      saved = true;
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      saving = false;
      if (saved) ref.invalidate(recentSearchesProvider(entry.owner));
    });
    if (!saved) {
      showFeedback(context, 'Riwayat pencarian belum tersimpan.');
    }
    final edited = await context.push<SearchCriteria>(criteria.uri.toString());
    if (mounted && edited != null) setState(() => restore(edited));
  }

  void useRoute(Airport from, Airport to, {SearchCriteria? criteria}) {
    setState(() {
      origin = from;
      destination = to;
      error = null;
      if (criteria != null) {
        departure = criteria.departure;
        round = criteria.returnDate != null;
        back = criteria.returnDate;
        pax = criteria.passengers;
        cabin = criteria.cabin;
      }
    });
    Scrollable.ensureVisible(
      context,
      duration: Motion.of(context, Motion.enter),
      curve: Motion.settle,
    );
  }

  Widget airportCell(Airport a, bool from) {
    final label = from ? 'Dari' : 'Ke';
    return Semantics(
      button: true,
      label: '$label: ${a.city}, ${a.code}',
      excludeSemantics: true,
      onTap: () => choose(from),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => choose(from),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: from
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              children: [
                Text(
                  label,
                  style: context.type.bodySmall!.copyWith(
                    color: context.ink.muted,
                  ),
                ),
                AnimatedSwitcher(
                  duration: Motion.of(context, Motion.selection),
                  child: Text(
                    a.code,
                    key: ValueKey(a.code),
                    style: context.type.headlineMedium!.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.6,
                    ),
                  ),
                ),
                Text(
                  a.city,
                  style: context.type.bodySmall!.copyWith(
                    color: context.ink.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final historyKey = recentSearchesProvider(ref.watch(entryProvider).owner);
    final history = ref.watch(historyKey);
    final recent = history.asData?.value ?? const <SearchCriteria>[];
    final today = travelDay(DateTime.now());
    final latest = DateTime(today.year + 2, 12, 31);
    final c = MediaQuery.textScalerOf(context);
    Widget pair(Widget left, Widget right) => LayoutBuilder(
      builder: (_, constraints) => constraints.maxWidth < 300 * c.scale(1)
          ? DesignColumn(gap: 8, children: [left, right])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 8),
                Expanded(child: right),
              ],
            ),
    );
    final featured =
        airports.where((a) => a.code == 'DPS').firstOrNull ?? airports.last;
    final jakarta = airports.where((a) => a.code == 'CGK').firstOrNull;
    final bali = airports.where((a) => a.code == 'DPS').firstOrNull;
    final swap = AerviaIconButton(
      icon: Icons.swap_horiz_rounded,
      label: 'Tukar bandara',
      onPressed: () {
        HapticFeedback.selectionClick();
        setState(() {
          final previousOrigin = origin;
          origin = destination;
          destination = previousOrigin;
          swaps++;
          error = null;
        });
      },
    );
    final form = SurfaceCard(
      padding: const EdgeInsets.all(16),
      raised: true,
      child: DesignColumn(
        gap: 12,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final r in [false, true])
                OptionChip(
                  r ? 'Pulang pergi' : 'Sekali jalan',
                  selected: round == r,
                  onSelected: (_) => setState(() {
                    round = r;
                    error = null;
                  }),
                ),
            ],
          ),
          LayoutBuilder(
            builder: (_, constraints) {
              final turn = AnimatedRotation(
                turns: swaps / 2,
                curve: Motion.settle,
                duration: Motion.of(context, Motion.selection),
                child: swap,
              );
              if (constraints.maxWidth < 225 * c.scale(1)) {
                return DesignColumn(
                  gap: 0,
                  children: [
                    airportCell(origin, true),
                    Center(child: turn),
                    airportCell(destination, false),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: airportCell(origin, true)),
                  turn,
                  Expanded(child: airportCell(destination, false)),
                ],
              );
            },
          ),
          const Divider(),
          DateSelector(
            label: 'Berangkat',
            value: departure,
            firstDate: today,
            lastDate: latest,
            onChanged: (date) => setState(() {
              departure = date;
              if (back?.isBefore(date) ?? false) back = null;
              error = null;
            }),
          ),
          AnimatedSize(
            duration: Motion.of(context, Motion.selection),
            alignment: Alignment.topCenter,
            child: round
                ? DateSelector(
                    label: 'Pulang',
                    value: back,
                    firstDate: departure != null && departure!.isAfter(today)
                        ? departure!
                        : today,
                    lastDate: latest,
                    onChanged: (d) => setState(() {
                      back = d;
                      error = null;
                    }),
                  )
                : const SizedBox.shrink(),
          ),
          pair(
            PassengerSelector(
              value: pax,
              onChanged: (n) => setState(() => pax = n),
            ),
            DropdownSelector<Cabin>(
              label: 'Kabin',
              value: cabin,
              options: Cabin.values,
              display: (v) => v.label,
              onChanged: (v) => setState(() => cabin = v),
            ),
          ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: context.type.bodyMedium!.copyWith(
                  color: context.colors.error,
                ),
              ),
            ),
          AerviaButton(
            'Cari penerbangan',
            icon: Icons.search,
            onPressed: search,
            loading: saving,
          ),
        ],
      ),
    );
    return DesignColumn(
      gap: 0,
      children: [
        Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 22,
              child: ColoredBox(color: Aviation.navy),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Reveal(child: form),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: DesignColumn(
            gap: 16,
            children: [
              if (jakarta != null && bali != null) ...[
                const SectionHeader('Rute populer'),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final to in [
                        bali,
                        ...airports.where(
                          (a) => const {
                            'UPG',
                            'KNO',
                            'YIA',
                            'LOP',
                            'BPN',
                          }.contains(a.code),
                        ),
                        jakarta,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: SizedBox(
                            width: 220,
                            child: _RouteShortcut(
                              from: to.code == 'CGK' ? bali : jakarta,
                              to: to,
                              detail: 'Lihat penerbangan',
                              featured: true,
                              onTap: () => useRoute(
                                to.code == 'CGK' ? bali : jakarta,
                                to,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (history.hasError)
                StateMessage(
                  title: "Riwayat belum dapat dimuat",
                  error: true,
                  onRetry: () => ref.invalidate(historyKey),
                ),
              if (recent.isNotEmpty) ...[
                const SectionHeader('Pencarian terakhir'),
                for (final item in recent)
                  if (airports.where((a) => a.code == item.origin).firstOrNull
                      case final from?)
                    if (airports
                            .where((a) => a.code == item.destination)
                            .firstOrNull
                        case final to?)
                      _RouteShortcut(
                        from: from,
                        to: to,
                        detail:
                            '${MaterialLocalizations.of(context).formatMediumDate(item.departure)} · ${item.passengers} orang · ${item.cabin.label}',
                        onTap: () => useRoute(from, to, criteria: item),
                      ),
              ],
              const SectionHeader('Jelajahi destinasi'),
              DestinationCard(
                city: featured.city,
                airport: featured.name,
                code: featured.code,
                onTap: () => useRoute(
                  featured.code == 'CGK'
                      ? bali ?? destination
                      : jakarta ?? origin,
                  featured,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RouteShortcut extends StatelessWidget {
  const _RouteShortcut({
    required this.from,
    required this.to,
    required this.detail,
    required this.onTap,
    this.featured = false,
  });
  final Airport from, to;
  final String detail;
  final VoidCallback onTap;
  final bool featured;
  @override
  Widget build(BuildContext context) {
    if (!featured) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.history, color: context.ink.muted),
        title: Text(
          '${from.code}  →  ${to.code}',
          style: context.type.titleMedium,
        ),
        subtitle: Text(detail),
        trailing: const Icon(Icons.north_east, size: 18),
        onTap: onTap,
      );
    }
    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 66,
              child: Ink.image(
                image: AssetImage('assets/editorial/${to.code}.jpg'),
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${from.code}  →  ${to.code}',
                          style: context.type.titleMedium,
                        ),
                      ),
                      Icon(Icons.north_east, size: 16, color: context.ink.info),
                    ],
                  ),
                  Text(
                    '${from.city} – ${to.city}',
                    style: context.type.bodySmall,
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
