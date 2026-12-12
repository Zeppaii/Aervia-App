import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/design_tokens.dart';

class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    curve: Motion.settle,
    duration: Motion.of(context, Motion.enter),
    child: child,
    builder: (_, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(
        offset: Offset(0, 8 * (1 - value)),
        child: child,
      ),
    ),
  );
}

/// [marker] accepts approved artwork with its original aspect ratio. The path
/// and endpoints remain useful on their own. Change the key to replay once.
class FlightPath extends StatelessWidget {
  const FlightPath({super.key, this.color, this.marker, this.animated = true});
  final Color? color;
  final Widget? marker;
  final bool animated;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 44,
      child: LayoutBuilder(
        builder: (context, c) => TweenAnimationBuilder<double>(
          tween: Tween(begin: animated ? 0 : 1, end: 1),
          duration: Motion.of(
            context,
            animated ? Motion.travel : Duration.zero,
          ),
          curve: Motion.glide,
          child: marker == null
              ? null
              : SizedBox.square(
                  dimension: 24,
                  child: FittedBox(fit: BoxFit.contain, child: marker),
                ),
          builder: (_, t, child) {
            final path = CustomPaint(
              painter: _RoutePainter(color ?? context.colors.primary, t),
            );
            if (child == null) return SizedBox.expand(child: path);
            final metric = _route(Size(c.maxWidth, 44)).computeMetrics().first;
            final tangent = metric.getTangentForOffset(metric.length * t)!;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: path),
                Positioned(
                  left: tangent.position.dx - 12,
                  top: tangent.position.dy - 12,
                  child: Transform.rotate(
                    angle: tangent.vector.direction,
                    child: child,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

Path _route(Size size) {
  final x = math.min(6.0, size.width / 4);
  return Path()
    ..moveTo(x, size.height * .72)
    ..quadraticBezierTo(
      size.width * .5,
      -size.height * .18,
      size.width - x,
      size.height * .72,
    );
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.color, this.progress);
  final Color color;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final metric = _route(size).computeMetrics().first;
    final paint = Paint()..color = color;
    for (double d = 0; d < metric.length; d += 6) {
      paint.color = color.withValues(
        alpha: d <= metric.length * progress ? .95 : .3,
      );
      canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.25, paint);
    }
    paint.color = color;
    for (final d in [0.0, metric.length]) {
      final p = metric.getTangentForOffset(d)!.position;
      canvas.drawCircle(
        p,
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(p, 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.progress != progress || old.color != color;
}

class RadarSurface extends StatelessWidget {
  const RadarSurface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [Color(0xff0b1c33), Color(0xff173459), Color(0xff245692)],
          stops: [0, .57, 1],
        ),
      ),
      child: CustomPaint(painter: const _Ranges(), child: child),
    ),
  );
}

class _Ranges extends CustomPainter {
  const _Ranges();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x216daaff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width * .96, size.height * .04);
    for (final ratio in [.13, .27, .41, .55, .69]) {
      canvas.drawCircle(center, size.width * ratio, paint);
    }
  }

  @override
  bool shouldRepaint(_Ranges old) => false;
}
