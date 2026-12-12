import 'package:flutter/material.dart';

import '../../app/theme/aervia_theme.dart';
import '../../app/theme/design_tokens.dart';
import 'buttons.dart';
import 'layout.dart';

enum Signal { info, success, warning, error }

Color signalColor(BuildContext context, Signal signal) => switch (signal) {
  Signal.info => context.ink.info,
  Signal.success => context.ink.success,
  Signal.warning => context.ink.warning,
  Signal.error => context.colors.error,
};

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, this.signal = Signal.info});
  final String label;
  final Signal signal;
  @override
  Widget build(BuildContext context) {
    final color = signalColor(context, signal);
    final brand = switch (signal) {
      Signal.info => Aviation.blue,
      Signal.success => Aviation.success,
      Signal.warning => Aviation.warning,
      Signal.error => Aviation.error,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(GeometryTokens.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.xs,
        ),
        child: Text(
          label,
          style: context.type.labelMedium!.copyWith(color: color),
        ),
      ),
    );
  }
}

class OptionChip extends StatelessWidget {
  const OptionChip(
    this.label, {
    super.key,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: onSelected,
    selectedColor: context.ink.tint,
    backgroundColor: context.colors.surface,
    checkmarkColor: context.colors.primary,
    labelStyle: context.type.labelLarge!.copyWith(
      color: selected ? context.colors.primary : context.ink.muted,
    ),
    side: BorderSide(
      color: selected ? context.colors.primary : context.ink.line,
    ),
    shape: const StadiumBorder(),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    chipAnimationStyle: ChipAnimationStyle(
      selectAnimation: AnimationStyle(
        duration: Motion.of(context, Motion.selection),
      ),
    ),
  );
}

class JourneyProgress extends StatelessWidget {
  const JourneyProgress({
    super.key,
    required this.step,
    required this.total,
    required this.label,
  }) : assert(total > 0 && step > 0 && step <= total);
  final int step, total;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '$step / $total',
    child: ExcludeSemantics(
      child: DesignColumn(
        gap: Space.sm,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Space.sm,
            children: [
              Text(label, style: context.type.titleMedium),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.ink.tint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  child: Text(
                    '$step / $total',
                    style: context.type.labelMedium!.copyWith(
                      color: context.ink.info,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: Space.xs),
                Expanded(
                  child: AnimatedContainer(
                    duration: Motion.of(context, Motion.selection),
                    height: i == step - 1 ? 6 : 3,
                    decoration: BoxDecoration(
                      color: i < step
                          ? context.colors.primary
                          : context.ink.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({
    super.key,
    this.label = 'Memuat',
    this.height = 16,
    this.width,
  });
  final String label;
  final double height;
  final double? width;
  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      controller.stop();
    } else if (!controller.isAnimating) {
      controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: FadeTransition(
      opacity: controller.drive(Tween(begin: .65, end: 1.0)),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: context.ink.line,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
  );
}

class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.title,
    this.detail,
    this.onRetry,
    this.error = false,
  });
  final String title;
  final String? detail;
  final VoidCallback? onRetry;
  final bool error;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: error,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          error ? Icons.error_outline_rounded : Icons.search_off_rounded,
          color: error ? context.colors.error : context.ink.muted,
        ),
        const SizedBox(height: Space.sm),
        Text(
          title,
          style: context.type.titleMedium,
          textAlign: TextAlign.center,
        ),
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(
              detail!,
              textAlign: TextAlign.center,
              style: context.type.bodyMedium!.copyWith(
                color: context.ink.muted,
              ),
            ),
          ),
        if (onRetry != null)
          AerviaButton('Coba lagi', onPressed: onRetry, kind: ButtonKind.text),
      ],
    ),
  );
}

Future<T?> showAerviaSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  sheetAnimationStyle: Motion.modal(context),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: ContentWidth(
          child: DesignColumn(
            children: [SectionHeader(title), builder(context)],
          ),
        ),
      ),
    ),
  ),
);
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: Motion.modal(context),
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: context.colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GeometryTokens.sheet),
        ),
        title: Text(title),
        content: Text(message),
        actions: [
          AerviaButton(
            cancelLabel,
            onPressed: () => Navigator.pop(context, false),
            kind: ButtonKind.text,
          ),
          AerviaButton(
            confirmLabel,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ) ??
    false;
void showFeedback(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message)),
      snackBarAnimationStyle: Motion.modal(context),
    );
}
