import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/layout.dart';
import '../domain/flight.dart';

Future<FlightFilters?> editFilters(
  BuildContext context,
  FlightFilters initial,
  Map<String, String> carriers,
) => showAerviaSheet<FlightFilters>(
  context,
  title: 'Filter penerbangan',
  builder: (_) => _Editor(initial, carriers),
);

class _Editor extends StatefulWidget {
  const _Editor(this.initial, this.carriers);
  final FlightFilters initial;
  final Map<String, String> carriers;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final airlines = {...widget.initial.airlines};
  late int? stops = widget.initial.stops;
  late final low = TextEditingController(
    text: widget.initial.minPrice?.toString() ?? '',
  );
  late final high = TextEditingController(
    text: widget.initial.maxPrice?.toString() ?? '',
  );
  late RangeValues depart = RangeValues(
    widget.initial.departFrom.toDouble(),
    widget.initial.departUntil.toDouble(),
  );
  late RangeValues arrive = RangeValues(
    widget.initial.arriveFrom.toDouble(),
    widget.initial.arriveUntil.toDouble(),
  );
  String? error;
  @override
  void dispose() {
    low.dispose();
    high.dispose();
    super.dispose();
  }

  void reset() => setState(() {
    airlines.clear();
    stops = null;
    low.clear();
    high.clear();
    depart = arrive = const RangeValues(0, 24);
    error = null;
  });
  void apply() {
    final min = int.tryParse(low.text), max = int.tryParse(high.text);
    if ((low.text.isNotEmpty && min == null) ||
        (high.text.isNotEmpty && max == null) ||
        (min != null && max != null && min > max)) {
      setState(() => error = 'Periksa batas harga minimum dan maksimum.');
      return;
    }
    Navigator.pop(
      context,
      FlightFilters(
        airlines: Set.unmodifiable(airlines),
        stops: stops,
        minPrice: min,
        maxPrice: max,
        departFrom: depart.start.round(),
        departUntil: depart.end.round(),
        arriveFrom: arrive.start.round(),
        arriveUntil: arrive.end.round(),
      ),
    );
  }

  Widget hours(
    String label,
    RangeValues range,
    ValueChanged<RangeValues> update,
  ) {
    String hour(double n) => '${n.round().toString().padLeft(2, '0')}:00';
    return DesignColumn(
      gap: 0,
      children: [
        Text(label, style: context.type.titleMedium),
        Text('${hour(range.start)} – ${hour(range.end)} · waktu setempat'),
        Semantics(
          label: label,
          child: RangeSlider(
            values: range,
            min: 0,
            max: 24,
            divisions: 24,
            labels: RangeLabels(hour(range.start), hour(range.end)),
            semanticFormatterCallback: hour,
            onChanged: (value) {
              if (value.end > value.start) setState(() => update(value));
            },
          ),
        ),
      ],
    );
  }

  Widget amount(String label, TextEditingController c) => TextField(
    controller: c,
    decoration: InputDecoration(labelText: label, prefixText: 'Rp '),
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
  );
  @override
  Widget build(BuildContext context) => DesignColumn(
    children: [
      Text('Maskapai', style: context.type.titleMedium),
      Wrap(
        spacing: 8,
        children: [
          for (final e in widget.carriers.entries)
            OptionChip(
              e.value,
              selected: airlines.contains(e.key),
              onSelected: (v) => setState(() {
                if (v) {
                  airlines.add(e.key);
                } else {
                  airlines.remove(e.key);
                }
              }),
            ),
        ],
      ),
      Text('Harga per orang', style: context.type.titleMedium),
      amount('Minimum', low),
      amount('Maksimum', high),
      if (error != null)
        Text(error!, style: TextStyle(color: context.colors.error)),
      Text('Jumlah transit', style: context.type.titleMedium),
      Wrap(
        spacing: 8,
        children: [
          for (final item in [
            (null, 'Semua'),
            (0, 'Langsung'),
            (1, '1 transit'),
            (2, '2+ transit'),
          ])
            OptionChip(
              item.$2,
              selected: stops == item.$1,
              onSelected: (_) => setState(() => stops = item.$1),
            ),
        ],
      ),
      hours('Jam berangkat', depart, (v) => depart = v),
      hours('Jam tiba', arrive, (v) => arrive = v),
      FilledButton(onPressed: apply, child: const Text('Terapkan filter')),
      TextButton(onPressed: reset, child: const Text('Atur ulang')),
    ],
  );
}
