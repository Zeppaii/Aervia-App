import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/motion.dart';
import '../../flight_search/data/flight_repository.dart';
import '../../flight_search/domain/flight.dart';
import '../../flight_search/domain/search_criteria.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../../home/application/airport_providers.dart';
import '../../home/domain/airport.dart';

const descriptions = {
  'CGK': 'Jelajahi Kota Tua, ruang seni, dan kuliner Betawi.',
  'DPS': 'Mulai dari Denpasar untuk menjelajahi pasar seni dan pesisir Bali.',
  'SUB': 'Susuri kawasan kota lama dan cicipi kuliner khas Jawa Timur.',
  'KNO': 'Jelajahi arsitektur kota dan kuliner khas Sumatra Utara.',
  'YIA': 'Susuri kampung batik, keraton, dan ruang seni Yogyakarta.',
  'UPG': 'Nikmati senja di Losari dan kuliner pesisir Sulawesi.',
  'BPN': 'Temukan pesisir dan kawasan hijau di Kalimantan Timur.',
  'LOP': 'Jelajahi pantai selatan dan desa tenun di Lombok.',
};
final exploreRoutesProvider = FutureProvider.autoDispose<List<ScheduledFlight>>(
  (ref) async {
    final repo = ref.watch(flightRepositoryProvider);
    final airports = (await ref.watch(airportsProvider.future))
        .where((a) => descriptions.containsKey(a.code));
    final day = travelDay(DateTime.now().toUtc().add(const Duration(hours: 7)));
    final routes = await Future.wait([
      for (final a in airports)
        for (final b in airports)
          if (a.code != b.code &&
              (a.code == 'CGK' ||
                  b.code == 'CGK' ||
                  (a.code == 'SUB' && b.code == 'DPS') ||
                  (a.code == 'DPS' && b.code == 'SUB')))
            repo.search((
              origin: a.code,
              destination: b.code,
              first: day,
              last: shiftDay(day, 6),
              cabin: Cabin.economy,
            )),
    ]).timeout(const Duration(seconds: 15));
    return [
      for (final flights in routes)
        if (flights.isNotEmpty)
          (flights..sort((a, b) => a.price.compareTo(b.price))).first,
    ]..sort((a, b) => a.price.compareTo(b.price));
  },
  retry: (_, _) => null,
);

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreState();
}

class _ExploreState extends ConsumerState<ExploreScreen> {
  String query = '';
  void search(String to, [String? from]) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.go(
      Uri(
        path: '/home',
        queryParameters: {
          'exploreTo': to,
          'exploreFrom': ?from,
          'selection': DateTime.now().microsecondsSinceEpoch.toString(),
        },
      ).toString(),
    );
  }

  Future<void> detail(Airport airport, ScheduledFlight? from) async {
    final go = await showAerviaSheet<bool>(
      context,
      title: airport.city,
      builder: (ctx) => DesignColumn(
        gap: 16,
        children: [
          DestinationCard(
            city: airport.city,
            airport: airport.name,
            code: airport.code,
          ),
          Text(
            '${airport.code} · ${airport.name}',
            style: ctx.type.titleMedium,
          ),
          Text(descriptions[airport.code]!),
          if (from != null)
            Text(
              'Mulai ${rupiah(from.price)} / orang dari ${from.origin} dalam 7 hari ke depan.',
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cari penerbangan ke sini'),
          ),
        ],
      ),
    );
    if (mounted && go == true) search(airport.code, from?.origin);
  }

  @override
  Widget build(BuildContext context) {
    final airports = ref.watch(airportsProvider),
        routes = ref.watch(exploreRoutesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Temukan destinasi')),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            key: const PageStorageKey('explore-feed'),
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Cari kota atau bandara',
                ),
                onChanged: (v) =>
                    setState(() => query = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 16),
              airports.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(airportsProvider),
                  child: const Text('Muat ulang destinasi'),
                ),
                data: (all) {
                  final options = all
                      .where(
                        (a) =>
                            descriptions.containsKey(a.code) &&
                            '${a.city} ${a.name} ${a.code}'
                                .toLowerCase()
                                .contains(query),
                      )
                      .toList();
                  final inventory = routes.asData?.value ?? [];
                  return DesignColumn(
                    gap: 12,
                    children: [
                      if (routes.isLoading) const LinearProgressIndicator(),
                      if (routes.hasError)
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(exploreRoutesProvider),
                          child: const Text('Muat ulang harga demo'),
                        ),
                      if (options.isEmpty)
                        const Text('Destinasi tidak ditemukan.'),
                      for (final airport
                          in options..sort((a, b) => a.code.compareTo(b.code)))
                        Builder(
                          builder: (_) {
                            final lowest = inventory
                                .where((f) => f.destination == airport.code)
                                .firstOrNull;
                            return Reveal(
                              child: DestinationCard(
                                city: airport.city,
                                airport: airport.name,
                                code: airport.code,
                                fare: lowest == null
                                    ? null
                                    : 'Mulai ${rupiah(lowest.price)} / orang',
                                onTap: () => detail(airport, lowest),
                              ),
                            );
                          },
                        ),
                      if (query.isEmpty && inventory.isNotEmpty) ...[
                        const SectionHeader('Rute domestik pilihan'),
                        for (final f in inventory)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${f.origin}  →  ${f.destination}'),
                            subtitle: Text('Mulai ${rupiah(f.price)} / orang'),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () => search(f.destination, f.origin),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
