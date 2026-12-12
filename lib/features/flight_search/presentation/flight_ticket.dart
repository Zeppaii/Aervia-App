import 'package:flutter/material.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/feedback.dart';
import '../../home/domain/airport.dart';
import '../domain/flight.dart';
import '../../saved/presentation/save_button.dart';
import '../../profile/data/travel_library.dart';

String rupiah(int price) =>
    'Rp${price.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.')}';
String elapsed(int m) =>
    [if (m >= 60) '${m ~/ 60}j', if (m % 60 != 0) '${m % 60}m'].join(' ');
String wallTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
String zoneName(String zone) => switch (zone) {
  'Asia/Jakarta' => 'WIB',
  'Asia/Makassar' => 'WITA',
  'Asia/Jayapura' => 'WIT',
  _ => zone,
};
String stopLabel(ScheduledFlight f) => f.stops == 0
    ? 'Langsung'
    : [
        '${f.stops} transit',
        ?f.via,
        if (f.layover != null) elapsed(f.layover!),
      ].join(' · ');

class FlightTicket extends StatelessWidget {
  const FlightTicket({
    super.key,
    required this.flight,
    required this.airports,
    required this.selected,
    required this.onSelect,
  });
  final ScheduledFlight flight;
  final Map<String, Airport> airports;
  final bool selected;
  final VoidCallback onSelect;
  @override
  Widget build(BuildContext context) {
    final f = flight;
    final leg = FlightLeg(
      origin: FlightStop(
        f.origin,
        airports[f.origin]?.city ?? f.origin,
        '${wallTime(f.departLocal)} ${zoneName(f.originZone)}',
      ),
      destination: FlightStop(
        f.destination,
        airports[f.destination]?.city ?? f.destination,
        '${wallTime(f.arriveLocal)} ${zoneName(f.destinationZone)}',
      ),
      airline: f.airline,
      number: f.number,
      duration: elapsed(f.minutes),
      stops: stopLabel(f),
    );
    return AnimatedContainer(
      duration: Motion.of(context, Motion.selection),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [context.ink.raised],
        border: Border.all(
          color: selected ? context.colors.primary : context.ink.line,
          width: selected ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadarSurface(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      f.airline,
                      style: context.type.labelLarge!.copyWith(
                        color: Aviation.white,
                      ),
                    ),
                    Text(
                      f.number,
                      style: context.type.labelLarge!.copyWith(
                        color: Aviation.sky,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ColoredBox(
              color: context.colors.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                child: DesignColumn(
                  gap: 8,
                  children: [
                    RouteIndicator(leg),
                    Text(
                      '${leg.duration}  ·  ${leg.stops}',
                      style: context.type.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const TicketPerforation(),
            ColoredBox(
              color: context.colors.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mulai / orang', style: context.type.bodySmall),
                        Text(
                          rupiah(f.price),
                          style: context.type.titleMedium!.copyWith(
                            color: context.colors.primary,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        SaveButton(SavedOption.fromFlight(f)),
                        TextButton(
                          onPressed: () =>
                              showFlightDetails(context, f, airports),
                          child: const Text('Detail'),
                        ),
                        FilledButton.tonal(
                          onPressed: onSelect,
                          child: Text(selected ? 'Terpilih' : 'Pilih'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showFlightDetails(
  BuildContext context,
  ScheduledFlight f,
  Map<String, Airport> airports,
) => showAerviaSheet<void>(
  context,
  title: 'Detail penerbangan',
  builder: (sheet) {
    final dates = MaterialLocalizations.of(sheet);
    Widget station(String label, String code, DateTime time, String zone) {
      final a = airports[code];
      return DesignColumn(
        gap: 4,
        children: [
          Text(
            label,
            style: sheet.type.labelLarge!.copyWith(color: sheet.ink.muted),
          ),
          Text(
            '${wallTime(time)} ${zoneName(zone)} · $code',
            style: sheet.type.titleLarge,
          ),
          Text(
            [
              a?.name,
              a?.city,
              dates.formatMediumDate(time),
            ].nonNulls.join(' · '),
          ),
        ],
      );
    }

    return DesignColumn(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${f.airline} · ${f.number}',
                style: sheet.type.titleMedium,
              ),
            ),
            SaveButton(SavedOption.fromFlight(f)),
          ],
        ),
        station('Berangkat', f.origin, f.departLocal, f.originZone),
        Text('${elapsed(f.minutes)} · ${stopLabel(f)}'),
        station('Tiba', f.destination, f.arriveLocal, f.destinationZone),
        if (f.aircraft != null) Text('Pesawat · ${f.aircraft}'),
        const Divider(),
        Text(
          'Tarif mulai ${rupiah(f.price)} / orang',
          style: sheet.type.titleMedium,
        ),
        Text([f.fares.first.family, ...f.fares.first.benefits].join(' · ')),
        Text(
          '${f.fares.length} opsi tarif · Biaya sudah termasuk',
          style: sheet.type.bodySmall,
        ),
      ],
    );
  },
);

Future<bool?> showSelection(
  BuildContext context,
  FlightSelection selection,
) => showAerviaSheet<bool>(
  context,
  title: 'Pilihan penerbangan',
  builder: (sheet) => DesignColumn(
    children: [
      for (final f in [selection.outbound, ?selection.inbound])
        DesignColumn(
          gap: 4,
          children: [
            Text(
              '${f.origin} → ${f.destination}',
              style: sheet.type.titleLarge,
            ),
            Text('${f.airline} · ${f.number}'),
            Text(
              '${MaterialLocalizations.of(sheet).formatMediumDate(f.departLocal)} · ${wallTime(f.departLocal)} ${zoneName(f.originZone)}',
            ),
            Text('${rupiah(f.price)} / orang'),
          ],
        ),
      const Divider(),
      Text(
        'Total mulai · ${selection.criteria.passengers} penumpang',
        style: sheet.type.labelLarge,
      ),
      Text(rupiah(selection.total), style: sheet.type.headlineSmall),
      Text('Inventaris demo · ${selection.criteria.cabin.label}'),
      FilledButton(
        onPressed: () => Navigator.pop(sheet, true),
        child: const Text('Pilih tarif'),
      ),
      OutlinedButton(
        onPressed: () => Navigator.pop(sheet),
        child: const Text('Kembali ke hasil'),
      ),
    ],
  ),
);
