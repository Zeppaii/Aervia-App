import 'package:flutter/material.dart';

/// Original Aervia editorial landscape. Content determines the height when
/// this surface is used as a header at large text sizes.
class DestinationLandscape extends StatelessWidget {
  const DestinationLandscape({super.key, this.height = 180, this.child});
  static const artwork = AssetImage('assets/editorial/wing.jpg');
  final double? height;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: height,
    decoration: const BoxDecoration(
      color: Color(0xff142d4c),
      image: DecorationImage(
        image: artwork,
        fit: BoxFit.cover,
        alignment: Alignment(.3, .12),
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            const Color(0x0010213b),
            Color(child == null ? 0x1910213b : 0xce0b1d35),
          ],
        ),
      ),
      child: child,
    ),
  );
}
