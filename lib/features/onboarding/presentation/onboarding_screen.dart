import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/entry_state.dart';
import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/buttons.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/motion.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  final pages = PageController();
  int index = 0;
  bool saving = false;
  static const slides = [
    (
      'Temukan tujuan berikutnya',
      'Jelajahi destinasi dan pilih bandara untuk memulai perjalananmu.',
    ),
    (
      'Pilih penerbanganmu',
      'Bandingkan rute, waktu berangkat, dan pilihan kabin dalam satu pencarian.',
    ),
    (
      'Rencanakan dengan mudah',
      'Mulai dari tanggal dan jumlah penumpang. Semua pilihan perjalananmu tersimpan dalam satu ringkasan.',
    ),
  ];
  Future<void> finish() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await ref.read(entryProvider).finishOnboarding();
    } catch (_) {
      if (mounted) {
        showFeedback(context, 'Preferensi belum tersimpan. Coba lagi.');
        setState(() => saving = false);
      }
    }
  }

  void next() {
    if (index == slides.length - 1) {
      finish();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(index + 1);
    } else {
      pages.nextPage(duration: Motion.enter, curve: Motion.settle);
    }
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ContentWidth(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Aervia', style: context.type.titleLarge),
                  ),
                  AerviaButton(
                    'Lewati',
                    kind: ButtonKind.text,
                    onPressed: saving ? null : finish,
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: pages,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => index = i),
                itemBuilder: (context, i) => SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: DesignColumn(
                    gap: 24,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: _Postcard(i),
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          slides[i].$1,
                          style: context.type.displaySmall,
                        ),
                      ),
                      Text(
                        slides[i].$2,
                        style: context.type.bodyLarge!.copyWith(
                          color: context.ink.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: DesignColumn(
                gap: 12,
                children: [
                  Semantics(
                    label: 'Halaman ${index + 1} dari 3',
                    child: Row(
                      children: [
                        for (var i = 0; i < slides.length; i++)
                          AnimatedContainer(
                            duration: Motion.of(context, Motion.selection),
                            margin: const EdgeInsets.only(right: 6),
                            height: 5,
                            width: i == index ? 28 : 8,
                            decoration: BoxDecoration(
                              color: i == index
                                  ? context.colors.primary
                                  : context.ink.line,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  AerviaButton(
                    index == 2 ? 'Mulai' : 'Lanjut',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: saving ? null : next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Postcard extends StatelessWidget {
  const _Postcard(this.index);
  final int index;
  @override
  Widget build(BuildContext context) {
    if (index == 0) {
      return const DestinationCard(
        city: 'Denpasar',
        airport: 'I Gusti Ngurah Rai · Bali',
        code: 'DPS',
      );
    }
    return RadarSurface(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DefaultTextStyle(
          style: context.type.titleMedium!.copyWith(color: Aviation.white),
          child: DesignColumn(
            gap: 20,
            children: [
              Text(
                index == 1 ? 'Rute penerbangan' : 'Rencana perjalanan',
                style: context.type.labelLarge!.copyWith(color: Aviation.sky),
              ),
              if (index == 1) ...[
                const Text('Jakarta   →   Denpasar'),
                const FlightPath(color: Aviation.sky),
                const Text('Sekali jalan  /  Pulang pergi'),
              ] else ...[
                const Row(
                  children: [
                    Icon(Icons.event_outlined, color: Aviation.sky),
                    SizedBox(width: 12),
                    Expanded(child: Text('Tanggal keberangkatan')),
                  ],
                ),
                const Divider(),
                const Row(
                  children: [
                    Icon(Icons.people_outline, color: Aviation.sky),
                    SizedBox(width: 12),
                    Expanded(child: Text('Penumpang & kabin')),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
