import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure_panel.dart';
import '../application/airport_providers.dart';

class AirportsScreen extends ConsumerWidget {
  const AirportsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final airports = ref.watch(airportsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bandara demo')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: airports.when(
              loading: () => const CircularProgressIndicator(
                semanticsLabel: 'Memuat bandara',
              ),
              error: (_, _) => FailurePanel(
                message: 'Daftar bandara belum dapat dimuat.',
                retry: () => ref.invalidate(airportsProvider),
              ),
              data: (items) => items.isEmpty
                  ? const Text('Belum ada bandara demo.')
                  : ListView.separated(
                      padding: const EdgeInsets.all(24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 32),
                      itemBuilder: (context, index) {
                        final airport = items[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              airport.code,
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text('${airport.name} · ${airport.city}'),
                          ],
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
