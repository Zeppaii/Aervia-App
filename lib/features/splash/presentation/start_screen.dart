import 'package:flutter/material.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({super.key, required this.onReady});
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Aviation.navy,
    body: LayoutBuilder(
      builder: (context, size) {
        final width = size.maxWidth.clamp(0.0, 600.0);
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.of(context, const Duration(milliseconds: 1350)),
          onEnd: () => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) onReady();
          }),
          builder: (context, progress, _) {
            final glide = Curves.easeOutCubic.transform(progress);
            final x =
                (size.maxWidth - width) / 2 + width * (-.48 + .69 * glide);
            final y = size.maxHeight * (.42 - .13 * glide);
            return Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/destinations/bali-dawn.jpg',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x1810213b),
                        Color(0x4610213b),
                        Color(0xed10213b),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: y + width * .16,
                  left: x - width * .48,
                  width: width * .58,
                  height: 2,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.transparent, Color(0x60ffffff)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: y,
                  left: x,
                  width: width * .73,
                  child: Transform.rotate(
                    angle: -.09,
                    child: Image.asset(
                      'assets/editorial/airliner.webp',
                      semanticLabel: 'Pesawat penumpang Aervia',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, .32),
                  child: SafeArea(
                    child: Opacity(
                      opacity: Curves.easeOut.transform(progress),
                      child: const FittedBox(
                        child: Text(
                          'Aervia',
                          style: TextStyle(
                            fontSize: 66,
                            letterSpacing: -4,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}
