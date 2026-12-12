import 'package:flutter/material.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/fields.dart';
import '../../../core/design/layout.dart';
import '../domain/airport.dart';

Future<Airport?> pickAirport(
  BuildContext context, {
  required List<Airport> airports,
  required String title,
  required String? excluded,
}) {
  var query = '';
  return showAerviaSheet<Airport>(
    context,
    title: title,
    builder: (sheet) => StatefulBuilder(
      builder: (context, update) {
        final filtered = airports.where(
          (a) => '${a.code} ${a.city} ${a.name}'.toLowerCase().contains(
            query.trim().toLowerCase(),
          ),
        );
        return DesignColumn(
          gap: Space.sm,
          children: [
            AerviaField(
              label: 'Cari kota atau bandara',
              kind: FieldKind.airport,
              onChanged: (v) => update(() => query = v),
            ),
            if (filtered.isEmpty)
              const StateMessage(title: 'Bandara tidak ditemukan'),
            for (final a in filtered)
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: a.code != excluded,
                leading: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.ink.tint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Text(
                      a.code,
                      style: context.type.labelLarge!.copyWith(
                        color: context.ink.info,
                      ),
                    ),
                  ),
                ),
                trailing: a.code == excluded
                    ? null
                    : const Icon(Icons.north_east_rounded, size: 16),
                title: Text(a.city),
                subtitle: Text(a.name),
                onTap: a.code == excluded
                    ? null
                    : () => Navigator.pop(sheet, a),
              ),
          ],
        );
      },
    ),
  );
}
