import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/aervia_theme.dart';
import '../../app/theme/design_tokens.dart';
import 'layout.dart';
import 'motion.dart';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.raised = false,
    this.padding = const EdgeInsets.all(Space.lg),
  });
  final Widget child;
  final EdgeInsets padding;
  final bool raised;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: raised ? null : Border.all(color: context.ink.line),
      borderRadius: BorderRadius.circular(GeometryTokens.card),
      boxShadow: raised ? [context.ink.raised] : null,
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// Localized presentation data. Time strings include the airport-local zone.
class FlightStop {
  const FlightStop(this.code, this.city, this.time);
  final String code, city, time;
}

class FlightLeg {
  const FlightLeg({
    required this.origin,
    required this.destination,
    required this.airline,
    required this.number,
    required this.duration,
    required this.stops,
  });
  final FlightStop origin, destination;
  final String airline, number, duration, stops;
}

class RouteIndicator extends StatelessWidget {
  const RouteIndicator(
    this.leg, {
    super.key,
    this.inverse = false,
    this.showTime = true,
  });
  final FlightLeg leg;
  final bool inverse, showTime;
  @override
  Widget build(BuildContext context) {
    final text = inverse ? Aviation.white : context.colors.onSurface;
    final accent = inverse ? const Color(0xffbed6f4) : context.ink.muted;
    Widget stop(FlightStop station, {bool end = false}) => Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          station.code,
          style: context.type.displaySmall!.copyWith(color: text),
        ),
        Text(
          station.city,
          textAlign: end ? TextAlign.end : TextAlign.start,
          style: context.type.bodyMedium!.copyWith(color: accent),
        ),
        if (showTime)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Text(
              station.time,
              style: context.type.labelLarge!.copyWith(color: text),
              textAlign: end ? TextAlign.end : TextAlign.start,
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        final stacked =
            c.maxWidth < 265 * MediaQuery.textScalerOf(context).scale(1);
        if (stacked) {
          return DesignColumn(
            gap: Space.sm,
            children: [
              stop(leg.origin),
              FlightPath(color: accent, animated: false),
              stop(leg.destination, end: true),
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 4, child: stop(leg.origin)),
            Expanded(
              flex: 3,
              child: FlightPath(color: accent, animated: false),
            ),
            Expanded(flex: 4, child: stop(leg.destination, end: true)),
          ],
        );
      },
    );
  }
}

class FlightInfoCard extends StatelessWidget {
  const FlightInfoCard({super.key, required this.leg, required this.price});
  final FlightLeg leg;
  final String price;
  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: DesignColumn(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.sm,
          children: [
            Text(leg.airline, style: context.type.titleMedium),
            Text(
              leg.number,
              style: context.type.labelLarge!.copyWith(
                color: context.ink.muted,
              ),
            ),
          ],
        ),
        RouteIndicator(leg),
        const Divider(),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.sm,
          runSpacing: Space.xs,
          children: [
            Text(
              '${leg.duration} · ${leg.stops}',
              style: context.type.bodySmall,
            ),
            Text(price, style: context.type.titleMedium),
          ],
        ),
      ],
    ),
  );
}

class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.leg,
    required this.date,
    required this.cabin,
    required this.caption,
  });
  final FlightLeg leg;
  final String date, cabin, caption;
  @override
  Widget build(BuildContext context) {
    final paper = context.colors.surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(GeometryTokens.sheet),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadarSurface(
            child: Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: DesignColumn(
                gap: Space.xl,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Space.sm,
                    runSpacing: Space.xs,
                    children: [
                      Text(
                        leg.airline,
                        style: context.type.titleMedium!.copyWith(
                          color: Aviation.white,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xff6682a6)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 8,
                          ),
                          child: Text(
                            leg.number,
                            style: context.type.labelSmall!.copyWith(
                              color: Aviation.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  RouteIndicator(leg, inverse: true, showTime: false),
                  Text(
                    '${leg.duration}   ·   ${leg.stops}',
                    style: context.type.bodySmall!.copyWith(
                      color: const Color(0xffbed6f4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ColoredBox(
            color: paper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: Space.md,
                spacing: Space.md,
                children: [_Detail('Tanggal', date), _Detail('Kabin', cabin)],
              ),
            ),
          ),
          const TicketPerforation(),
          ColoredBox(
            color: paper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.md,
                runSpacing: Space.sm,
                children: [
                  Text(
                    caption,
                    style: context.type.bodySmall!.copyWith(
                      color: context.ink.muted,
                    ),
                  ),
                  const TicketBarcode(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: context.type.bodySmall!.copyWith(color: context.ink.muted),
      ),
      const SizedBox(height: 4),
      Text(value, style: context.type.labelLarge),
    ],
  );
}

class TicketPerforation extends StatelessWidget {
  const TicketPerforation({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 16),
    painter: _TearLine(context.colors.surface, context.ink.line),
  );
}

class TicketBarcode extends StatelessWidget {
  const TicketBarcode({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(70, 20),
      painter: _Bars(context.colors.onSurface),
    ),
  );
}

class _TearLine extends CustomPainter {
  const _TearLine(this.paper, this.ink);
  final Color paper, ink;
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & s)
      ..addOval(
        Rect.fromCircle(center: Offset(0, s.height / 2), radius: s.height / 2),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(s.width, s.height / 2),
          radius: s.height / 2,
        ),
      );
    canvas.clipRect(Offset.zero & s);
    canvas.drawPath(path, Paint()..color = paper);
    final pen = Paint()
      ..color = ink
      ..strokeWidth = 1;
    for (var x = 14.0; x < s.width - 14; x += 8) {
      canvas.drawLine(
        Offset(x, s.height / 2),
        Offset(math.min(x + 4, s.width - 14), s.height / 2),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_TearLine old) => old.paper != paper || old.ink != ink;
}

class _Bars extends CustomPainter {
  const _Bars(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    const widths = [1, 3, 2, 1, 4, 1, 2, 3, 1, 2];
    final pen = Paint()..color = color;
    var x = 0.0;
    var i = 0;
    while (x < s.width) {
      final w = widths[i++ % widths.length].toDouble();
      canvas.drawRect(
        Rect.fromLTWH(x, 0, math.min(w, s.width - x), s.height),
        pen,
      );
      x += w + 2;
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.color != color;
}

class FareOptionCard extends StatelessWidget {
  const FareOptionCard({
    super.key,
    required this.title,
    required this.price,
    required this.benefit,
    required this.selected,
    required this.onTap,
  });
  final String title, price, benefit;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    enabled: onTap != null,
    child: AnimatedContainer(
      duration: Motion.of(context, Motion.selection),
      curve: Motion.settle,
      decoration: BoxDecoration(
        color: selected ? context.ink.tint : context.colors.surface,
        borderRadius: BorderRadius.circular(GeometryTokens.card),
        border: Border.all(
          color: selected ? context.colors.primary : context.ink.line,
          width: selected ? 2 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(GeometryTokens.card),
          child: Padding(
            padding: const EdgeInsets.all(Space.base),
            child: DesignColumn(
              gap: Space.sm,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: context.type.titleMedium),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected
                          ? context.colors.primary
                          : context.ink.muted,
                    ),
                  ],
                ),
                Text(price, style: context.type.titleLarge),
                Text(
                  benefit,
                  style: context.type.bodySmall!.copyWith(
                    color: context.ink.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class DestinationCard extends StatelessWidget {
  const DestinationCard({
    super.key,
    required this.city,
    required this.airport,
    required this.code,
    this.image,
    this.onTap,
    this.fare,
  });
  final String city, airport, code;
  final String? fare;
  final ImageProvider? image;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Aviation.navy,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(20),
    child: Ink(
      decoration: BoxDecoration(
        image: DecorationImage(
          image:
              image ??
              AssetImage(
                const {
                      'CGK',
                      'DPS',
                      'SUB',
                      'KNO',
                      'YIA',
                      'UPG',
                      'BPN',
                      'LOP',
                    }.contains(code)
                    ? 'assets/editorial/$code.jpg'
                    : 'assets/editorial/wing.jpg',
              ),
          fit: BoxFit.cover,
        ),
      ),
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .34, 1],
            colors: [Color(0x26081826), Color(0x08081826), Color(0xf5091929)],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xcc10213b),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        code,
                        style: context.type.labelMedium!.copyWith(
                          color: Colors.white,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 64),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        city,
                        style: context.type.headlineMedium!.copyWith(
                          color: Colors.white,
                          letterSpacing: -1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (onTap != null)
                      const Icon(Icons.arrow_outward, color: Colors.white),
                  ],
                ),
                Text(
                  airport,
                  style: context.type.bodyMedium!.copyWith(color: Colors.white),
                ),
                if (fare != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      fare!,
                      style: context.type.labelLarge!.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class BookingSummaryCard extends StatelessWidget {
  const BookingSummaryCard({
    super.key,
    required this.items,
    required this.totalLabel,
    required this.total,
  });
  final List<({String label, String amount})> items;
  final String totalLabel, total;
  @override
  Widget build(BuildContext context) {
    Widget line(String name, String value, TextStyle? style) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: Space.md,
      children: [
        Text(name, style: style),
        Text(value, style: style),
      ],
    );
    return SurfaceCard(
      child: DesignColumn(
        gap: Space.md,
        children: [
          for (final item in items)
            line(item.label, item.amount, context.type.bodyMedium),
          const Divider(),
          line(totalLabel, total, context.type.titleMedium),
        ],
      ),
    );
  }
}
