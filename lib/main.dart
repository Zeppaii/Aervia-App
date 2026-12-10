import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/theme/aervia_theme.dart';
import 'core/config/app_environment.dart';
import 'core/errors/failure_panel.dart';
import 'features/auth/application/session_provider.dart';
import 'features/auth/data/session_sources.dart';
import 'features/home/application/airport_providers.dart';
import 'features/home/data/airport_sources.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({
    super.key,
    this.environment = const AppEnvironment.fromBuild(),
  });
  final AppEnvironment environment;
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late Future<SupabaseClient?> connection = connect();

  Future<SupabaseClient?> connect() async {
    final env = widget.environment;
    if (env.mode == BackendMode.demo) return null;
    final instance = await Supabase.initialize(
      url: env.url,
      publishableKey: env.publishableKey,
    );
    return instance.client;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SupabaseClient?>(
    future: connection,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        final client = snapshot.data;
        return ProviderScope(
          overrides: [
            if (client != null) ...[
              sessionRepositoryProvider.overrideWithValue(
                SupabaseSession(client.auth),
              ),
              airportRepositoryProvider.overrideWithValue(
                SupabaseAirports(client),
              ),
            ],
          ],
          child: const AerviaApp(),
        );
      }
      return MaterialApp(
        theme: Aviation.theme,
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: snapshot.hasError
                    ? FailurePanel(
                        message: snapshot.error is FormatException
                            ? 'Periksa konfigurasi Supabase lalu jalankan ulang aplikasi.'
                            : 'Koneksi Supabase belum tersedia.',
                        retry: snapshot.error is FormatException
                            ? null
                            : () => setState(() => connection = connect()),
                      )
                    : const CircularProgressIndicator(
                        semanticsLabel: 'Memulai Aervia',
                      ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
