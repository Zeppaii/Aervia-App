import 'package:flutter/material.dart';

import '../../app/theme/design_tokens.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'layout.dart';

enum FieldKind { text, password, search, airport }

class AerviaField extends StatefulWidget {
  const AerviaField({
    super.key,
    required this.label,
    this.kind = FieldKind.text,
    this.hint,
    this.helper,
    this.controller,
    this.onChanged,
    this.validator,
    this.enabled = true,
    this.focusNode,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
  });
  final String label;
  final String? hint, helper;
  final FieldKind kind;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final FormFieldValidator<String>? validator;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool enabled;
  @override
  State<AerviaField> createState() => _FieldState();
}

class _FieldState extends State<AerviaField> {
  bool hidden = true;
  @override
  Widget build(BuildContext context) {
    final password = widget.kind == FieldKind.password;
    final icon = switch (widget.kind) {
      FieldKind.airport => Icons.location_on_outlined,
      FieldKind.search => Icons.search,
      _ => null,
    };
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      autofillHints: widget.autofillHints,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      obscureText: password && hidden,
      autocorrect: !password,
      enableSuggestions: !password,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        helperText: widget.helper,
        prefixIcon: icon == null ? null : Icon(icon),
        suffixIcon: password
            ? IconButton(
                tooltip: hidden
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                onPressed: widget.enabled
                    ? () => setState(() => hidden = !hidden)
                    : null,
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
    );
  }
}

class SelectField extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.error,
    this.helper,
  });
  final String label, value;
  final String? error, helper;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.all(Space.base),
        backgroundColor: Color.alphaBlend(
          context.ink.tint.withValues(alpha: .45),
          context.colors.surface,
        ),
        side: error == null
            ? BorderSide.none
            : BorderSide(color: context.colors.error),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GeometryTokens.control),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: context.type.bodySmall!.copyWith(
                    color: context.ink.muted,
                  ),
                ),
                Text(value, style: context.type.titleMedium),
                if (error != null || helper != null)
                  Text(
                    error ?? helper!,
                    style: context.type.bodySmall!.copyWith(
                      color: error != null
                          ? context.colors.error
                          : context.ink.muted,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.expand_more, size: 20),
        ],
      ),
    ),
  );
}

class DateSelector extends StatelessWidget {
  const DateSelector({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.includeYear = false,
    this.error,
  });
  final String label;
  final String? error;
  final DateTime? value;
  final DateTime firstDate, lastDate;
  final bool includeYear;
  final ValueChanged<DateTime>? onChanged;
  @override
  Widget build(BuildContext context) => SelectField(
    label: label,
    icon: Icons.calendar_today_outlined,
    value: value == null
        ? 'Pilih tanggal'
        : includeYear
        ? MaterialLocalizations.of(context).formatCompactDate(value!)
        : MaterialLocalizations.of(context).formatMediumDate(value!),
    error: error,
    onTap: onChanged == null
        ? null
        : () async {
            final initial = value == null
                ? null
                : value!.isBefore(firstDate)
                ? firstDate
                : value!.isAfter(lastDate)
                ? lastDate
                : value;
            final result = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: firstDate,
              lastDate: lastDate,
            );
            if (result != null && context.mounted) onChanged!(result);
          },
  );
}

class PassengerSelector extends StatelessWidget {
  const PassengerSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 9,
  }) : assert(value >= 1 && value <= max);
  final int value, max;
  final ValueChanged<int>? onChanged;
  @override
  Widget build(BuildContext context) => SelectField(
    label: 'Penumpang',
    value: '$value orang',
    icon: Icons.people_outline,
    onTap: onChanged == null
        ? null
        : () async {
            var draft = value;
            final result = await showAerviaSheet<int>(
              context,
              title: 'Jumlah penumpang',
              builder: (context) => StatefulBuilder(
                builder: (context, setSheet) => DesignColumn(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AerviaIconButton(
                          icon: Icons.remove,
                          label: 'Kurangi penumpang',
                          onPressed: draft > 1
                              ? () => setSheet(() => draft--)
                              : null,
                        ),
                        Flexible(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              '$draft',
                              style: context.type.headlineMedium,
                            ),
                          ),
                        ),
                        AerviaIconButton(
                          icon: Icons.add,
                          label: 'Tambah penumpang',
                          onPressed: draft < max
                              ? () => setSheet(() => draft++)
                              : null,
                        ),
                      ],
                    ),
                    AerviaButton(
                      'Terapkan',
                      onPressed: () => Navigator.pop(context, draft),
                    ),
                  ],
                ),
              ),
            );
            if (result != null && context.mounted) onChanged!(result);
          },
  );
}

class DropdownSelector<T extends Object> extends StatelessWidget {
  const DropdownSelector({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.display,
    required this.onChanged,
  });
  final String label;
  final T value;
  final List<T> options;
  final String Function(T) display;
  final ValueChanged<T>? onChanged;
  @override
  Widget build(BuildContext context) => SelectField(
    label: label,
    value: display(value),
    icon: Icons.tune,
    onTap: onChanged == null
        ? null
        : () async {
            final selected = await showAerviaSheet<T>(
              context,
              title: label,
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in options)
                    ListTile(
                      selected: option == value,
                      title: Text(display(option)),
                      trailing: option == value
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(context, option),
                    ),
                ],
              ),
            );
            if (selected != null && context.mounted) onChanged!(selected);
          },
  );
}
