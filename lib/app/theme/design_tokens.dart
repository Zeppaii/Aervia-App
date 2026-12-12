import 'package:flutter/material.dart';

abstract final class Space {
  static const xs = 4.0,
      sm = 8.0,
      md = 12.0,
      base = 16.0,
      lg = 20.0,
      xl = 24.0,
      xxl = 32.0,
      section = 40.0;
}

abstract final class GeometryTokens {
  static const control = 12.0, card = 16.0, sheet = 20.0, pill = 100.0;
  static const tap = 48.0, content = 600.0;
  static const hairline = 1.0, focus = 2.0;
}

abstract final class Motion {
  static const press = Duration(milliseconds: 100);
  static const selection = Duration(milliseconds: 180);
  static const enter = Duration(milliseconds: 280);
  static const travel = Duration(milliseconds: 850);
  static const settle = Curves.easeOutCubic;
  static const glide = Curves.easeInOutCubic;
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  static AnimationStyle modal(BuildContext context) => AnimationStyle(
    duration: of(context, enter),
    reverseDuration: of(context, selection),
    curve: settle,
    reverseCurve: Curves.easeInCubic,
  );
}

@immutable
class AviationInk extends ThemeExtension<AviationInk> {
  const AviationInk({
    required this.muted,
    required this.line,
    required this.tint,
    required this.success,
    required this.warning,
    required this.info,
    required this.shadow,
  });
  final Color muted, line, tint, success, warning, info, shadow;
  static const light = AviationInk(
    muted: Color(0xff4d617b),
    line: Color(0xffc8d5e5),
    tint: Color(0xffe2edfc),
    success: Color(0xff13704f),
    warning: Color(0xff865400),
    info: Color(0xff2158a9),
    shadow: Color(0x1210213b),
  );
  static const dark = AviationInk(
    muted: Color(0xffb0c3da),
    line: Color(0xff3a506b),
    tint: Color(0xff233c5c),
    success: Color(0xff77dbad),
    warning: Color(0xffffcd7d),
    info: Color(0xffa4ccff),
    shadow: Color(0x33000000),
  );
  BoxShadow get raised =>
      BoxShadow(color: shadow, blurRadius: 16, offset: const Offset(0, 4));
  @override
  AviationInk copyWith({
    Color? muted,
    Color? line,
    Color? tint,
    Color? success,
    Color? warning,
    Color? info,
    Color? shadow,
  }) => AviationInk(
    muted: muted ?? this.muted,
    line: line ?? this.line,
    tint: tint ?? this.tint,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    info: info ?? this.info,
    shadow: shadow ?? this.shadow,
  );
  @override
  AviationInk lerp(AviationInk? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AviationInk(
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      tint: mix(tint, other.tint),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      info: mix(info, other.info),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension DesignContext on BuildContext {
  AviationInk get ink => Theme.of(this).extension<AviationInk>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get type => Theme.of(this).textTheme;
}
