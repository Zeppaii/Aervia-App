import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../flight_search/domain/search_criteria.dart';
import '../flight_search/presentation/flight_results.dart';
import '../payment/domain/receipt.dart';
import '../trips/presentation/trips_screen.dart';

import '../../app/theme/aervia_theme.dart';
import '../../app/theme/design_tokens.dart';
import '../../core/design/buttons.dart';
import '../../core/design/cards.dart';
import '../../core/design/feedback.dart';
import '../../core/design/fields.dart';
import '../../core/design/layout.dart';
import '../../core/design/motion.dart';

const _leg = FlightLeg(
  origin: FlightStop('CGK', 'Jakarta', '09.00 WIB'),
  destination: FlightStop('DPS', 'Denpasar', '11.50 WITA'),
  airline: 'Aervia Demo Air',
  number: 'AV 101',
  duration: '1 j 50 m',
  stops: 'Langsung',
);

class CardSpecimens extends StatefulWidget {
  const CardSpecimens({super.key});
  @override
  State<CardSpecimens> createState() => _CardsState();
}

class _CardsState extends State<CardSpecimens> {
  int fare = 0;
  final sampleTrip = BookingReceipt.fromJson({
    'id': 'studio-trip',
    'reference': 'AV-STUDIO',
    'confirmed': '2026-12-10T02:00:00Z',
    'local': true,
    'total': 925000,
    'method': 'qris',
    'legs': [
      {
        'flight': 'studio-flight',
        'origin': 'CGK',
        'destination': 'DPS',
        'depart': '2026-12-17T09:00:00',
        'arrive': '2026-12-17T11:50:00',
        'originZone': 'Asia/Jakarta',
        'destinationZone': 'Asia/Makassar',
        'airline': 'Aervia Demo Air',
        'number': 'AV 101',
        'minutes': 110,
        'stops': 0,
        'cabin': 'economy',
        'family': 'Light',
        'benefits': ['Kabin 7 kg'],
        'people': [
          {'name': 'Penumpang demo', 'seat': '4A', 'kg': 0},
        ],
      },
    ],
  });
  @override
  Widget build(BuildContext context) {
    final fares = [
      FareOptionCard(
        title: 'Light',
        price: 'Rp925.000',
        benefit: 'Kabin 7 kg',
        selected: fare == 0,
        onTap: () => setState(() => fare = 0),
      ),
      FareOptionCard(
        title: 'Flex',
        price: 'Rp1.175.000',
        benefit: 'Bagasi 15 kg',
        selected: fare == 1,
        onTap: () => setState(() => fare = 1),
      ),
    ];
    return DesignColumn(
      gap: Space.xl,
      children: [
        const TicketCard(
          leg: _leg,
          date: '17 Des 2026',
          cabin: 'Ekonomi',
          caption: 'Contoh tiket · Demo',
        ),
        const SectionHeader('Contoh perjalanan demo'),
        TripCard(
          sampleTrip,
          now: DateTime.utc(2026, 12, 16),
          onTap: () => showDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: Text(sampleTrip.reference),
              content: Text(sampleTrip.shareText),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ),
        ),
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Pilihan tarif'),
            LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth <
                    320 * MediaQuery.textScalerOf(context).scale(1)) {
                  return DesignColumn(gap: Space.md, children: fares);
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: fares[0]),
                    const SizedBox(width: 12),
                    Expanded(child: fares[1]),
                  ],
                );
              },
            ),
          ],
        ),
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Hasil penerbangan'),
            const FlightInfoCard(leg: _leg, price: 'Rp925.000'),
            OutlinedButton(
              onPressed: () {
                final now = DateTime.now();
                final criteria = SearchCriteria(
                  origin: 'CGK',
                  destination: 'DPS',
                  departure: DateTime(now.year, now.month, now.day + 1),
                  returnDate: DateTime(now.year, now.month, now.day + 3),
                  passengers: 1,
                  cabin: Cabin.economy,
                );
                Navigator.of(context).push(
                  MaterialPageRoute<SearchCriteria>(
                    builder: (_) =>
                        ProviderScope(child: FlightResults(criteria)),
                  ),
                );
              },
              child: const Text('Buka hasil demo'),
            ),
          ],
        ),
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Ringkasan harga'),
            BookingSummaryCard(
              items: [
                (
                  label: fare == 0 ? 'Tarif Light' : 'Tarif Flex',
                  amount: fare == 0 ? 'Rp850.000' : 'Rp1.100.000',
                ),
                (label: 'Pajak & biaya', amount: 'Rp75.000'),
              ],
              totalLabel: 'Total',
              total: fare == 0 ? 'Rp925.000' : 'Rp1.175.000',
            ),
          ],
        ),
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Destinasi'),
            DestinationCard(
              city: 'Denpasar',
              code: 'DPS',
              airport: 'I Gusti Ngurah Rai · Bali',
              onTap: () => showAerviaSheet<void>(
                context,
                title: 'Denpasar',
                builder: (_) => const Text('I Gusti Ngurah Rai · DPS'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ControlSpecimens extends StatefulWidget {
  const ControlSpecimens({super.key});
  @override
  State<ControlSpecimens> createState() => _ControlState();
}

class _ControlState extends State<ControlSpecimens> {
  int people = 1;
  DateTime? date = DateTime(2026, 12, 17);
  String cabin = 'Ekonomi', route = 'Sekali jalan', airport = '', query = '';
  final form = GlobalKey<FormState>();
  late final today = DateUtils.dateOnly(DateTime.now());
  @override
  Widget build(BuildContext context) {
    void report() => showFeedback(context, 'Tombol aktif');
    return DesignColumn(
      gap: Space.xl,
      children: [
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Tombol'),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                AerviaButton(
                  'Utama',
                  onPressed: report,
                  icon: Icons.arrow_forward_rounded,
                ),
                AerviaButton(
                  'Sekunder',
                  kind: ButtonKind.secondary,
                  onPressed: report,
                ),
                AerviaButton(
                  'Garis',
                  kind: ButtonKind.outlined,
                  onPressed: report,
                ),
                AerviaButton('Teks', kind: ButtonKind.text, onPressed: report),
                const AerviaButton('Nonaktif', onPressed: null),
                const AerviaButton('Memuat', onPressed: null, loading: true),
                AerviaIconButton(
                  icon: Icons.info_outline,
                  label: 'Info tombol',
                  onPressed: report,
                ),
              ],
            ),
          ],
        ),
        Form(
          key: form,
          child: DesignColumn(
            children: [
              const SectionHeader('Identitas'),
              AerviaField(
                label: 'Nama penumpang',
                helper: 'Sesuai identitas perjalanan',
                validator: (s) => s == null || s.trim().isEmpty
                    ? 'Masukkan nama penumpang.'
                    : null,
              ),
              const AerviaField(label: 'Kata sandi', kind: FieldKind.password),
              AerviaButton(
                'Periksa isian',
                kind: ButtonKind.outlined,
                onPressed: () {
                  if (form.currentState!.validate()) {
                    showFeedback(context, 'Isian valid');
                  }
                },
              ),
            ],
          ),
        ),
        DesignColumn(
          children: [
            const SectionHeader('Pencarian'),
            AerviaField(
              label: 'Cari bandara',
              kind: FieldKind.airport,
              hint: 'Kota atau kode IATA',
              onChanged: (s) => setState(() => airport = s),
            ),
            if (airport.isNotEmpty)
              Text(_matching(['CGK · Jakarta', 'DPS · Denpasar'], airport)),
            AerviaField(
              label: 'Cari destinasi',
              kind: FieldKind.search,
              onChanged: (s) => setState(() => query = s),
            ),
            if (query.isNotEmpty)
              Text(_matching(['Jakarta', 'Denpasar'], query)),
            Wrap(
              spacing: Space.sm,
              children: [
                for (final r in ['Sekali jalan', 'Pulang pergi'])
                  OptionChip(
                    r,
                    selected: route == r,
                    onSelected: (_) => setState(() => route = r),
                  ),
              ],
            ),
            DateSelector(
              label: 'Keberangkatan',
              value: date,
              firstDate: DateTime(2020),
              lastDate: DateTime(today.year + 5, 12, 31),
              onChanged: (v) => setState(() => date = v),
            ),
            PassengerSelector(
              value: people,
              onChanged: (v) => setState(() => people = v),
            ),
            DropdownSelector(
              label: 'Kelas kabin',
              value: cabin,
              options: const ['Ekonomi', 'Bisnis'],
              display: (v) => v,
              onChanged: (v) => setState(() => cabin = v),
            ),
          ],
        ),
      ],
    );
  }

  String _matching(List<String> options, String typed) {
    final items = options
        .where(
          (value) => value.toLowerCase().contains(typed.trim().toLowerCase()),
        )
        .toList();
    return items.isEmpty ? 'Tidak ada hasil.' : items.join('  ·  ');
  }
}

class StyleSpecimens extends StatelessWidget {
  const StyleSpecimens({super.key});
  @override
  Widget build(BuildContext context) {
    final swatches = {
      'Midnight Navy': Aviation.navy,
      'Aviation Blue': Aviation.blue,
      'Sky Blue': Aviation.sky,
      'Soft Blue Surface': Aviation.surface,
      'White': Aviation.white,
    };
    return DesignColumn(
      gap: Space.xl,
      children: [
        DesignColumn(
          gap: Space.md,
          children: [
            const SectionHeader('Palet Aviation Blue'),
            SurfaceCard(
              child: DesignColumn(
                children: [
                  for (final entry in swatches.entries)
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: entry.value,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: context.ink.line),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            entry.key,
                            style: context.type.labelLarge,
                          ),
                        ),
                        Text(
                          '#${entry.value.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
                          style: context.type.bodySmall,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        const SectionHeader('Plus Jakarta Sans'),
        SurfaceCard(
          child: DesignColumn(
            children: [
              for (final sample in [
                ('Display', context.type.displaySmall),
                ('Judul halaman', context.type.headlineMedium),
                ('Judul bagian', context.type.titleLarge),
                ('Judul kartu', context.type.titleMedium),
                ('Isi paragraf', context.type.bodyLarge),
                ('Keterangan', context.type.bodySmall),
                ('LABEL', context.type.labelSmall),
              ])
                Text(sample.$1, style: sample.$2),
            ],
          ),
        ),
        const SectionHeader('Status'),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusBadge('Informasi'),
            StatusBadge('Berhasil', signal: Signal.success),
            StatusBadge('Tertunda', signal: Signal.warning),
            StatusBadge('Gagal', signal: Signal.error),
          ],
        ),
      ],
    );
  }
}

class FeedbackSpecimens extends StatefulWidget {
  const FeedbackSpecimens({super.key});
  @override
  State<FeedbackSpecimens> createState() => _FeedbackState();
}

class _FeedbackState extends State<FeedbackSpecimens> {
  int replay = 0, step = 1;
  bool failed = true;
  @override
  Widget build(BuildContext context) => DesignColumn(
    gap: Space.xl,
    children: [
      SurfaceCard(
        child: DesignColumn(
          children: [
            const SectionHeader('Jalur penerbangan'),
            FlightPath(key: ValueKey(replay)),
            Reveal(
              key: ValueKey('route-$replay'),
              child: Text(
                'Jakarta  →  Denpasar',
                textAlign: TextAlign.center,
                style: context.type.labelLarge,
              ),
            ),
            AerviaButton(
              'Putar ulang',
              icon: Icons.replay_rounded,
              kind: ButtonKind.secondary,
              onPressed: () => setState(() => replay++),
            ),
          ],
        ),
      ),
      SurfaceCard(
        child: DesignColumn(
          children: [
            JourneyProgress(
              label: ['Pilih tarif', 'Penumpang', 'Tinjau'][step - 1],
              step: step,
              total: 3,
            ),
            AerviaButton(
              'Ganti langkah',
              kind: ButtonKind.text,
              onPressed: () => setState(() => step = step % 3 + 1),
            ),
          ],
        ),
      ),
      const SectionHeader('Memuat'),
      const SurfaceCard(
        child: DesignColumn(
          gap: Space.sm,
          children: [
            LoadingSkeleton(),
            Align(
              alignment: Alignment.centerLeft,
              child: LoadingSkeleton(width: 120),
            ),
          ],
        ),
      ),
      const SectionHeader('Kosong & gagal'),
      const SurfaceCard(
        child: StateMessage(
          title: 'Belum ada penerbangan',
          detail: 'Coba tanggal atau bandara lain.',
        ),
      ),
      SurfaceCard(
        child: failed
            ? StateMessage(
                title: 'Contoh gagal memuat',
                error: true,
                onRetry: () => setState(() => failed = false),
              )
            : AerviaButton(
                'Ulangi contoh gagal',
                kind: ButtonKind.text,
                onPressed: () => setState(() => failed = true),
              ),
      ),
      const SectionHeader('Lapisan dialog'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          AerviaButton(
            'Buka lembar',
            kind: ButtonKind.secondary,
            onPressed: () => showAerviaSheet<void>(
              context,
              title: 'Detail penerbangan',
              builder: (sheet) => DesignColumn(
                children: [
                  const FlightInfoCard(leg: _leg, price: 'Rp925.000'),
                  AerviaButton('Tutup', onPressed: () => Navigator.pop(sheet)),
                ],
              ),
            ),
          ),
          AerviaButton(
            'Buka dialog',
            kind: ButtonKind.outlined,
            onPressed: () async {
              if (await confirmAction(
                    context,
                    title: 'Atur ulang contoh?',
                    message: 'Langkah dan status akan kembali ke awal.',
                    confirmLabel: 'Atur ulang',
                  ) &&
                  mounted) {
                setState(() {
                  step = 1;
                  failed = true;
                  replay++;
                });
              }
            },
          ),
          AerviaButton(
            'Pesan singkat',
            kind: ButtonKind.text,
            onPressed: () => showFeedback(context, 'Contoh pesan singkat'),
          ),
        ],
      ),
    ],
  );
}
