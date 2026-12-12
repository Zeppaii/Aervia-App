import 'package:flutter/material.dart';

import '../../../app/theme/design_tokens.dart';
import '../domain/flight.dart';
import '../domain/search_criteria.dart';
import 'flight_ticket.dart';

class FlightDates extends StatefulWidget {
  const FlightDates({
    super.key,
    required this.query,
    required this.selected,
    required this.flights,
    required this.onSelect,
  });
  final FlightQuery query;
  final DateTime selected;
  final List<ScheduledFlight> flights;
  final ValueChanged<DateTime> onSelect;
  @override
  State<FlightDates> createState() => _FlightDatesState();
}

class _FlightDatesState extends State<FlightDates> {
  final active = GlobalKey();
  @override
  void initState() {
    super.initState();
    reveal();
  }

  @override
  void didUpdateWidget(FlightDates old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected || old.query != widget.query) reveal();
  }

  void reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = active.currentContext;
      if (ctx == null) return;
      Scrollable.of(ctx).position.ensureVisible(
        ctx.findRenderObject()!,
        alignment: 0.4,
        duration: Motion.of(ctx, Motion.selection),
        curve: Motion.settle,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (
            var d = widget.query.first;
            !d.isAfter(widget.query.last);
            d = shiftDay(d, 1)
          )
            buildDay(context, d, dates),
        ],
      ),
    );
  }

  Widget buildDay(
    BuildContext context,
    DateTime d,
    MaterialLocalizations dates,
  ) {
    final selected = d == widget.selected;
    final prices = widget.flights.where((f) => f.onDay(d)).map((f) => f.price);
    final cheapest = prices.isEmpty
        ? null
        : prices.reduce((a, b) => a < b ? a : b);
    final color = selected
        ? context.colors.onPrimary
        : context.colors.onSurface;
    final date = dates.formatMediumDate(d);
    final label = cheapest == null ? 'Kosong' : rupiah(cheapest);
    return Padding(
      key: selected ? active : ValueKey(calendarDate(d)),
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$date, $label',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => widget.onSelect(d),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.selection),
            constraints: const BoxConstraints(minWidth: 76, minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: selected ? context.colors.primary : context.colors.surface,
              border: Border.all(
                color: selected ? context.colors.primary : context.ink.line,
              ),
            ),
            child: Column(
              children: [
                Text(
                  ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'][d.weekday -
                      1],
                  style: context.type.labelSmall!.copyWith(color: color),
                ),
                Text(
                  '${d.day}',
                  style: context.type.titleLarge!.copyWith(color: color),
                ),
                Text(
                  label,
                  style: context.type.labelSmall!.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
