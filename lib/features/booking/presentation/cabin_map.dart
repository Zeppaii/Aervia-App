import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/layout.dart';
import '../../flight_search/presentation/flight_ticket.dart';
import '../domain/booking_draft.dart';

enum SeatAppearance {
  free('Tersedia', null),
  paid('Berbayar', Icons.add),
  selected('Pilihan Anda', Icons.check),
  other('Penumpang lain', Icons.group),
  occupied('Terisi', Icons.person),
  blocked('Ditutup', Icons.close);

  const SeatAppearance(this.label, this.icon);
  final String label;
  final IconData? icon;
}

class CabinMap extends StatelessWidget {
  const CabinMap({
    super.key,
    required this.leg,
    required this.passenger,
    required this.onSelect,
  });
  final BookingLeg leg;
  final int passenger;
  final ValueChanged<String> onSelect;
  SeatAppearance appearance(CabinSeat s) {
    if (s.occupied) return SeatAppearance.occupied;
    if (s.blocked) return SeatAppearance.blocked;
    if (leg.seats[passenger]?.number == s.number) {
      return SeatAppearance.selected;
    }
    if (leg.seats.values.any((v) => v.number == s.number)) {
      return SeatAppearance.other;
    }
    return s.price > 0 ? SeatAppearance.paid : SeatAppearance.free;
  }

  @override
  Widget build(BuildContext context) {
    final rows = <int, Map<String, CabinSeat>>{};
    for (final s in leg.inventory.seats) {
      (rows[s.row] ??= {})[s.letter] = s;
    }
    if (rows.isEmpty) {
      return const Text(
        'Peta kursi belum tersedia untuk segmen ini. Anda dapat melanjutkan tanpa kursi.',
      );
    }
    final numbers = rows.keys.toList()..sort();
    final letters = leg.inventory.seats.map((s) => s.letter).toSet().toList()
      ..sort();
    final split = (letters.length / 2).ceil();
    return DesignColumn(
      gap: 12,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (final state in SeatAppearance.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SeatGlyph(state: state, small: true),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(state.label, style: context.type.bodySmall),
                  ),
                ],
              ),
          ],
        ),
        LayoutBuilder(
          builder: (context, c) {
            final width = math.max(c.maxWidth, letters.length * 48.0 + 46);
            Widget row(int? number) {
              Widget cell(String l) {
                final seat = rows[number]?[l];
                if (number == null) {
                  return Expanded(
                    child: Center(
                      child: Text(l, style: context.type.labelMedium),
                    ),
                  );
                }
                if (seat == null) {
                  return const Expanded(child: SizedBox(height: 48));
                }
                final state = appearance(seat);
                final enabled =
                    state == SeatAppearance.free ||
                    state == SeatAppearance.paid ||
                    state == SeatAppearance.selected;
                final owner = leg.seats.entries
                    .where((e) => e.value.number == seat.number)
                    .firstOrNull
                    ?.key;
                void tap() {
                  HapticFeedback.selectionClick();
                  onSelect(seat.number);
                }

                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: state == SeatAppearance.selected,
                    enabled: enabled,
                    label: [
                      'Kursi ${seat.number}',
                      seat.position,
                      state.label,
                      if (owner != null) 'Penumpang $owner',
                      rupiah(seat.price),
                    ].join(', '),
                    onTap: enabled ? tap : null,
                    child: ExcludeSemantics(
                      child: InkWell(
                        key: ValueKey('seat-${seat.number}'),
                        onTap: enabled ? tap : null,
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          height: 48,
                          child: Center(child: _SeatGlyph(state: state)),
                        ),
                      ),
                    ),
                  ),
                );
              }

              return Row(
                children: [
                  for (final l in letters.take(split)) cell(l),
                  SizedBox(
                    width: 32,
                    child: Center(
                      child: number == null
                          ? const SizedBox.shrink()
                          : FittedBox(
                              child: Text(
                                '$number',
                                style: context.type.labelSmall!.copyWith(
                                  color: context.ink.muted,
                                ),
                              ),
                            ),
                    ),
                  ),
                  for (final l in letters.skip(split)) cell(l),
                ],
              );
            }

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Container(
                width: width,
                padding: const EdgeInsets.fromLTRB(6, 20, 6, 18),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.elliptical(138, 64),
                    bottom: Radius.circular(20),
                  ),
                  border: Border.all(color: context.ink.line, width: 2),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.keyboard_double_arrow_up,
                      size: 22,
                      color: context.colors.primary,
                    ),
                    Text(
                      'DEPAN',
                      style: context.type.labelSmall!.copyWith(
                        letterSpacing: 2,
                        color: context.ink.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kabin ${leg.flight.cabin.label}',
                      style: context.type.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    row(null),
                    const SizedBox(height: 4),
                    for (final n in numbers) row(n),
                    const SizedBox(height: 8),
                    const Divider(),
                    Text('Belakang kabin', style: context.type.bodySmall),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SeatGlyph extends StatelessWidget {
  const _SeatGlyph({required this.state, this.small = false});
  final SeatAppearance state;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final (fill, edge, ink) = switch (state) {
      SeatAppearance.selected => (
        context.colors.primary,
        context.colors.primary,
        context.colors.onPrimary,
      ),
      SeatAppearance.paid => (
        context.ink.tint,
        context.colors.primary,
        context.colors.primary,
      ),
      SeatAppearance.free => (
        context.colors.surface,
        context.ink.muted,
        context.ink.muted,
      ),
      SeatAppearance.other => (
        context.ink.tint,
        context.ink.info,
        context.ink.info,
      ),
      SeatAppearance.occupied || SeatAppearance.blocked => (
        context.ink.line,
        context.ink.line,
        context.colors.onSurface,
      ),
    };
    final w = small ? 18.0 : 34.0, h = small ? 18.0 : 36.0;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: w * .09,
            right: w * .09,
            top: 1,
            bottom: h * .12,
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.selection),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(small ? 3 : 7),
                border: Border.all(color: edge, width: 1.3),
              ),
              child: state.icon == null
                  ? null
                  : Icon(state.icon, size: small ? 11 : 17, color: ink),
            ),
          ),
          if (!small)
            Positioned(
              left: w * .21,
              right: w * .21,
              bottom: h * .22,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: edge.withValues(alpha: .48),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          for (final left in [true, false])
            Positioned(
              left: left ? 0 : null,
              right: left ? null : 0,
              top: h * .4,
              bottom: h * .12,
              child: Container(
                width: w * .11,
                decoration: BoxDecoration(
                  color: edge,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Positioned(
            left: w * .13,
            right: w * .13,
            bottom: 0,
            height: h * .15,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: edge,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
