import 'package:flutter/material.dart';

import '../../app/theme/design_tokens.dart';

enum ButtonKind { primary, secondary, outlined, text }

class AerviaButton extends StatelessWidget {
  const AerviaButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = ButtonKind.primary,
    this.icon,
    this.loading = false,
    this.loadingLabel = 'Memuat',
  });
  final String label, loadingLabel;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final IconData? icon;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = kind == ButtonKind.primary ? c.onPrimary : c.primary;
    final bg = switch (kind) {
      ButtonKind.primary => c.primary,
      ButtonKind.secondary => context.ink.tint,
      _ => Colors.transparent,
    };
    final disabled = onPressed == null && !loading;
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style:
          FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: loading ? bg : context.ink.tint,
            disabledForegroundColor: loading ? fg : context.ink.muted,
            minimumSize: const Size(GeometryTokens.tap, GeometryTokens.tap),
            padding: const EdgeInsets.symmetric(
              horizontal: Space.lg,
              vertical: Space.md,
            ),
            animationDuration: Motion.of(context, Motion.selection),
          ).copyWith(
            foregroundBuilder: (context, states, child) => AnimatedScale(
              scale: states.contains(WidgetState.pressed) ? .98 : 1,
              duration: Motion.of(context, Motion.press),
              child: child,
            ),
            side: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.focused)) {
                return BorderSide(
                  color: kind == ButtonKind.primary ? c.onPrimary : c.primary,
                  width: 2,
                );
              }
              return kind == ButtonKind.outlined
                  ? BorderSide(color: disabled ? context.ink.line : c.outline)
                  : BorderSide.none;
            }),
          ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.sm,
        children: [
          if (loading)
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: fg,
                value: MediaQuery.disableAnimationsOf(context) ? .75 : null,
              ),
            )
          else if (icon != null)
            Icon(icon, size: 18),
          Text(loading ? loadingLabel : label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class AerviaIconButton extends StatelessWidget {
  const AerviaIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      foregroundColor: context.colors.onSurface,
      backgroundColor: context.ink.tint,
      minimumSize: const Size.square(GeometryTokens.tap),
    ),
    icon: Icon(icon, size: 20),
  );
}
