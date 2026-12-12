import 'package:flutter/material.dart';

import 'core/design/destination_landscape.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'features/profile/data/travel_library.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'app/router/entry_state.dart';
import 'core/services/travel_preferences.dart';
import 'features/flight_search/data/search_history.dart';
import 'features/flight_search/data/flight_repository.dart';
import 'features/booking/data/booking_repository.dart';
import 'features/payment/data/payment_repository.dart';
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
  runApp(const _Launch());
}

class _Launch extends StatefulWidget {
  const _Launch();

  @override
  State<_Launch> createState() => _LaunchState();
}

class _LaunchState extends State<_Launch> {
  Future<List<void>>? artwork;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) {
      artwork ??= Future.wait([
        precacheImage(
          const AssetImage('assets/editorial/airliner.webp'),
          context,
        ),
        precacheImage(
          const AssetImage('assets/destinations/bali-dawn.jpg'),
          context,
        ),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const Bootstrap();
    return FutureBuilder<List<void>>(
      future: artwork,
      builder: (_, state) => state.connectionState == ConnectionState.done
          ? const Bootstrap()
          : const ColoredBox(
              color: Aviation.navy,
              child: Center(
                child: Text(
                  'Aervia',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 48,
                    letterSpacing: -3,
                    fontWeight: FontWeight.w800,
                    color: Aviation.white,
                  ),
                ),
              ),
            ),
    );
  }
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

typedef _Connection = ({SupabaseClient? client, TravelPreferences preferences});

class _BootstrapState extends State<Bootstrap> {
  late Future<_Connection> connection = connect();

  Future<_Connection> connect() async {
    final env = widget.environment;
    final mode = env.mode;
    final preferences = TravelPreferences(
      await SharedPreferences.getInstance(),
    );
    if (mode == BackendMode.demo) {
      return (client: null, preferences: preferences);
    }
    final instance = await Supabase.initialize(
      url: env.url,
      publishableKey: env.publishableKey,
    );
    return (client: instance.client, preferences: preferences);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Connection>(
    future: connection,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError) {
        final connection = snapshot.requireData;
        final client = connection.client;
        final localPayments = LocalPayments(
          Future.value(connection.preferences),
        );
        return ProviderScope(
          overrides: [
            preferencesProvider.overrideWithValue(connection.preferences),
            libraryProvider.overrideWithValue(
              client == null
                  ? LocalLibrary(vault: const FlutterSecureStorage())
                  : ConnectedLibrary(client),
            ),
            paymentRepositoryProvider.overrideWithValue(
              client == null
                  ? localPayments
                  : ConnectedPayments(
                      client,
                      cache: const FlutterSecureStorage(),
                    ),
            ),
            if (client == null)
              bookingRepositoryProvider.overrideWithValue(
                DemoBooking(
                  claimedSeats: (flight) =>
                      localPayments.claimed(connection.preferences, flight),
                ),
              ),
            if (client != null) ...[
              bookingRepositoryProvider.overrideWithValue(
                ConnectedBooking(client),
              ),
              flightRepositoryProvider.overrideWithValue(
                SupabaseFlights(client),
              ),
              searchHistoryProvider.overrideWithValue(
                SupabaseSearchHistory(client),
              ),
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
        darkTheme: Aviation.darkTheme,
        debugShowCheckedModeBanner: false,
        home: snapshot.hasError
            ? Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: FailurePanel(
                        message: snapshot.error is FormatException
                            ? 'Periksa konfigurasi Supabase lalu jalankan ulang aplikasi.'
                            : 'Koneksi Supabase belum tersedia.',
                        retry: snapshot.error is FormatException
                            ? null
                            : () => setState(() => connection = connect()),
                      ),
                    ),
                  ),
                ),
              )
            : const Scaffold(
                backgroundColor: Aviation.navy,
                body: DestinationLandscape(
                  height: double.infinity,
                  child: Center(
                    child: Text(
                      'Aervia',
                      semanticsLabel: 'Memulai Aervia',
                      style: TextStyle(
                        fontSize: 64,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -4,
                        color: Aviation.white,
                      ),
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
