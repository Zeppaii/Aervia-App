import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/buttons.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../../home/domain/airport.dart';
import '../domain/receipt.dart';
import '../data/payment_repository.dart';

void ticketHome(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.go('/home');
  } else {
    Navigator.popUntil(context, (r) => r.isFirst);
  }
}

const itineraryAction = kIsWeb ? 'Salin itinerari' : 'Bagikan itinerari';
const itineraryIcon = kIsWeb ? Icons.copy : Icons.ios_share;

Future<void> shareItinerary(
  BuildContext context,
  BookingReceipt receipt,
) async {
  try {
    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: receipt.shareText));
      if (context.mounted) showFeedback(context, 'Itinerari demo disalin.');
      return;
    }
    await const MethodChannel('dev.aervia/itinerary')
        .invokeMethod<void>('share', receipt.shareText);
  } on PlatformException catch (_) {
    if (context.mounted) {
      showFeedback(
        context,
        kIsWeb
            ? 'Izin menyalin belum tersedia.'
            : 'Lembar berbagi belum tersedia.',
      );
    }
  } on MissingPluginException catch (_) {
    if (context.mounted) {
      showFeedback(context, 'Lembar berbagi belum tersedia di perangkat ini.');
    }
  }
}

class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({
    super.key,
    required this.id,
    this.digital = false,
    this.initialSegment = 0,
    this.initialPassenger = 0,
  });
  final int initialSegment, initialPassenger;
  final String id;
  final bool digital;
  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  late int segment = widget.initialSegment, passenger = widget.initialPassenger;
  void openDetail(bool digital) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/${digital ? 'ticket' : 'confirmation'}/${widget.id}');
      return;
    }
    final scope = ProviderScope.containerOf(context, listen: false);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => UncontrolledProviderScope(
          container: scope,
          child: TicketScreen(id: widget.id, digital: digital),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receipt = ref.watch(ticketProvider(widget.id));
    final dates = MaterialLocalizations.of(context);
    Widget content(BookingReceipt r) {
      segment = segment.clamp(0, r.legs.length - 1);
      passenger = passenger.clamp(0, r.legs[segment].people.length - 1);
      final l = r.legs[segment], p = l.people[passenger];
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
        stops: l.stops == 0 ? 'Langsung' : '${l.stops} transit',
      );
      final changeSegment = r.legs.length > 1
          ? Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < r.legs.length; i++)
                  ChoiceChip(
                    label: Text(i == 0 ? 'Pergi' : 'Pulang'),
                    selected: i == segment,
                    onSelected: (_) => setState(() => segment = i),
                  ),
              ],
            )
          : null;
      if (!widget.digital) {
        return DesignColumn(
          gap: 16,
          children: [
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .82, end: 1),
                duration: Motion.of(context, Motion.enter),
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: context.ink.success.withValues(alpha: .14),
                  child: Icon(
                    r.cancelled
                        ? Icons.event_busy_outlined
                        : Icons.check_rounded,
                    size: 40,
                    color: context.ink.success,
                  ),
                ),
              ),
            ),
            Text(
              r.cancelled ? 'Pemesanan dibatalkan' : 'Pemesanan terkonfirmasi',
              textAlign: TextAlign.center,
              style: context.type.headlineMedium,
            ),
            Text(
              'Itinerari demo Anda tersimpan.',
              textAlign: TextAlign.center,
              style: context.type.bodyMedium,
            ),
            ?changeSegment,
            Reveal(
              child: TicketCard(
                leg: route,
                date: dates.formatMediumDate(l.depart),
                cabin: l.cabin.label,
                caption: 'AERVIA · DEMO BOOKING',
              ),
            ),
            SurfaceCard(
              child: DesignColumn(
                children: [
                  Text(
                    'Referensi Aervia · ${r.source}',
                    style: context.type.labelMedium,
                  ),
                  SelectableText(r.reference, style: context.type.titleMedium),
                  const Divider(),
                  Text(
                    '${l.people.length} penumpang',
                    style: context.type.titleMedium,
                  ),
                  for (final person in l.people)
                    Text(
                      '${person.name} · ${person.seat ?? 'Tanpa pilihan kursi'}',
                    ),
                  const Divider(),
                  Text(
                    'Total pembayaran simulasi',
                    style: context.type.labelMedium,
                  ),
                  Text(rupiah(r.total), style: context.type.titleLarge),
                ],
              ),
            ),
            if (GoRouter.maybeOf(context) != null)
              OutlinedButton(
                onPressed: () => context.go('/trips'),
                child: const Text('Lihat semua perjalanan'),
              ),
            TextButton(
              onPressed: () => ticketHome(context),
              child: const Text('Kembali ke beranda'),
            ),
          ],
        );
      }
      return DesignColumn(
        gap: 16,
        children: [
          ?changeSegment,
          if (l.people.length > 1)
            DropdownButtonFormField<int>(
              initialValue: passenger,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Penumpang'),
              items: [
                for (var i = 0; i < l.people.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      l.people[i].name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (i) {
                if (i != null) setState(() => passenger = i);
              },
            ),
          Reveal(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: context.colors.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RadarSurface(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: DesignColumn(
                          gap: 16,
                          children: [
                            Text(
                              r.cancelled
                                  ? 'E-TICKET DIBATALKAN'
                                  : 'AERVIA   /   DEMO BOOKING',
                              style: context.type.labelLarge?.copyWith(
                                color: Aviation.sky,
                                letterSpacing: 1.5,
                              ),
                            ),
                            RouteIndicator(route, inverse: true),
                            Text(
                              '${l.airline} · ${l.number} · ${elapsed(l.minutes)}',
                              style: context.type.bodyMedium?.copyWith(
                                color: Aviation.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: DesignColumn(
                        gap: 12,
                        children: [
                          _Field('Penumpang', p.name),
                          _Field(
                            'Keberangkatan',
                            '${dates.formatFullDate(l.depart)} · ${wallTime(l.depart)} ${zoneName(l.originZone)}',
                          ),
                          _Field(
                            'Kedatangan',
                            '${dates.formatFullDate(l.arrive)} · ${wallTime(l.arrive)} ${zoneName(l.destinationZone)}',
                          ),
                          _Field(
                            'Kursi · Kabin',
                            '${p.seat ?? 'Tanpa pilihan'} · ${l.cabin.label} · ${l.family}',
                          ),
                          _Field(
                            'Bagasi',
                            [
                              ...l.benefits.where(
                                (b) => RegExp(
                                  'kabin|bagasi',
                                  caseSensitive: false,
                                ).hasMatch(b),
                              ),
                              if (p.kg > 0) 'Tambahan ${p.kg} kg',
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                    const TicketPerforation(),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: DesignColumn(
                        gap: 8,
                        children: [
                          Text(
                            'DEMO BOOKING · ${r.source}',
                            style: context.type.labelLarge?.copyWith(
                              color: context.ink.info,
                            ),
                          ),
                          SelectableText(
                            r.reference,
                            style: context.type.titleMedium,
                          ),
                          if (!r.cancelled)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: TicketBarcode(),
                            ),
                          const Text(
                            'Itinerari simulasi. Tidak berlaku untuk boarding.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AerviaButton(
            itineraryAction,
            icon: itineraryIcon,
            onPressed: () => shareItinerary(context, r),
          ),
          AerviaButton(
            'Detail pemesanan',
            kind: ButtonKind.secondary,
            onPressed: () => GoRouter.maybeOf(context) == null
                ? openDetail(false)
                : context.push('/trips/${widget.id}'),
          ),
          TextButton(
            onPressed: () => ticketHome(context),
            child: const Text('Kembali ke beranda'),
          ),
        ],
      );
    }

    Widget unavailable() => DesignColumn(
      children: [
        const Text('Itinerari belum dapat dibuka.'),
        AerviaButton(
          'Coba lagi',
          onPressed: () => ref.invalidate(ticketProvider(widget.id)),
        ),
        TextButton(
          onPressed: () => ticketHome(context),
          child: const Text('Kembali ke beranda'),
        ),
      ],
    );
    return Scaffold(
      bottomNavigationBar: !widget.digital && receipt.value != null
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: AerviaButton(
                  'Lihat e-ticket',
                  icon: Icons.confirmation_number_outlined,
                  onPressed: () => openDetail(true),
                ),
              ),
            )
          : null,
      appBar: AppBar(
        title: Text(widget.digital ? 'E-ticket digital' : 'Konfirmasi Aervia'),
      ),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              receipt.when(
                data: (r) => r == null ? unavailable() : content(r),
                error: (_, _) => unavailable(),
                loading: () => const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => DesignColumn(
    gap: 2,
    children: [
      Text(
        label,
        style: context.type.labelMedium?.copyWith(color: context.ink.muted),
      ),
      Text(value, style: context.type.titleMedium),
    ],
  );
}
