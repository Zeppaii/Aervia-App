import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/aervia_theme.dart';
import '../../auth/domain/session_repository.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.access,
    this.sessionError = false,
  });
  final AccessState access;
  final bool sessionError;

  @override
  Widget build(BuildContext context) {
    final status = sessionError
        ? 'Sesi belum dapat diverifikasi.'
        : switch (access) {
            AccessState.localDemo => 'Demo lokal',
            AccessState.signedOut => 'Supabase · Belum masuk',
            AccessState.signedIn => 'Supabase · Sesi aktif',
          };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Aviation.navy,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF193A65), Aviation.navy, Color(0xFF0C192E)],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                      minWidth: constraints.maxWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 360),
                            builder: (context, opacity, child) =>
                                Opacity(opacity: opacity, child: child),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Aervia',
                                style: TextStyle(
                                  color: Aviation.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 64,
                                  letterSpacing: -4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            status,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Aviation.sky),
                          ),
                          if (!sessionError &&
                              access != AccessState.signedOut) ...[
                            const SizedBox(height: 40),
                            FilledButton(
                              onPressed: () => context.goNamed('airports'),
                              child: const Text('Lihat bandara'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
