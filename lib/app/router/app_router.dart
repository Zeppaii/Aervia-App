import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/flight_search/domain/search_criteria.dart';
import '../../features/flight_search/presentation/flight_results.dart';
import '../../features/home/presentation/airports_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/travel_shell.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/splash/presentation/start_screen.dart';
import 'entry_state.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/trips/presentation/trips_screen.dart';
import '../../features/trips/presentation/trip_detail.dart';
import '../../features/saved/presentation/saved_screen.dart';
import '../../features/payment/presentation/payment_screen.dart';
import '../../features/payment/presentation/ticket_screen.dart';
import '../../features/booking/domain/booking_draft.dart';
import '../../features/booking/application/booking_controller.dart';
import '../../features/booking/presentation/booking_screen.dart';

CustomTransitionPage<void> _page(
  BuildContext context,
  GoRouterState state,
  Widget child,
) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: Motion.of(context, Motion.enter),
  reverseTransitionDuration: Motion.of(context, Motion.selection),
  child: child,
  transitionsBuilder: (_, animation, _, child) {
    final easing = animation.drive(CurveTween(curve: Motion.settle));
    return FadeTransition(
      opacity: easing,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.025, 0),
          end: Offset.zero,
        ).animate(easing),
        child: child,
      ),
    );
  },
);
final routerProvider = Provider<GoRouter>((ref) {
  final entry = ref.watch(entryProvider);
  String? pendingTicket;
  String? activeOwner;
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: entry,
    redirect: (_, state) {
      final path = state.uri.path;
      final previousOwner = activeOwner;
      activeOwner = entry.admitted ? entry.owner : null;
      if (previousOwner != null &&
          activeOwner != null &&
          previousOwner != activeOwner) {
        pendingTicket = null;
        return '/home';
      }
      if ((!entry.opened || !entry.admitted) &&
          RegExp(r'^/(ticket|confirmation|trips)/[0-9a-fA-F-]{36}$')
              .hasMatch(path)) {
        pendingTicket = state.uri.toString();
      }
      if (!entry.opened) return path == '/' ? null : '/';
      if (entry.access == AccessState.passwordRecovery) {
        return path == '/reset' ? null : '/reset';
      }
      if (!entry.preferences.onboarded && !entry.admitted) {
        return path == '/onboarding' ? null : '/onboarding';
      }
      const public = {'/login', '/register', '/forgot'};
      if (!entry.admitted) {
        return public.contains(path) && (!entry.demo || path != '/forgot')
            ? null
            : '/login';
      }
      if (public.contains(path) ||
          {'/', '/onboarding', '/reset'}.contains(path)) {
        final next = pendingTicket ?? '/home';
        pendingTicket = null;
        return next;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/trips/:id',
        pageBuilder: (c, s) =>
            _page(c, s, TripDetailScreen(s.pathParameters['id']!)),
      ),
      for (final page in ProfilePage.values.where(
        (p) => p != ProfilePage.overview,
      ))
        GoRoute(
          path: '/profile/${page.name}',
          pageBuilder: (c, s) => _page(c, s, ProfileScreen(page)),
        ),
      GoRoute(
        path: '/checkout',
        redirect: (_, _) {
          final draft = ref.read(bookingProvider);
          return draft?.step == BookingStep.review
              ? null
              : draft?.step.path ?? '/home';
        },
        pageBuilder: (c, s) => _page(c, s, const PaymentScreen()),
      ),
      for (final digital in [false, true])
        GoRoute(
          path: '/${digital ? 'ticket' : 'confirmation'}/:id',
          pageBuilder: (c, s) => _page(
            c,
            s,
            TicketScreen(
              key: ValueKey(s.uri.path),
              id: s.pathParameters['id']!,
              digital: digital,
              initialSegment:
                  int.tryParse(s.uri.queryParameters['segment'] ?? '') ?? 0,
              initialPassenger:
                  int.tryParse(s.uri.queryParameters['passenger'] ?? '') ?? 0,
            ),
          ),
        ),
      GoRoute(
        path: '/booking/:step',
        redirect: (_, s) {
          final draft = ref.read(bookingProvider);
          if (draft != null && draft.step.name != s.pathParameters['step']) {
            return draft.step.path;
          }
          return null;
        },
        pageBuilder: (c, s) => _page(c, s, const BookingScreen()),
      ),
      GoRoute(
        path: '/',
        name: 'start',
        pageBuilder: (context, state) =>
            _page(context, state, StartScreen(onReady: entry.finishSplash)),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) =>
            _page(context, state, const OnboardingScreen()),
      ),
      for (final (path, page) in [
        ('/login', AuthPage.login),
        ('/register', AuthPage.register),
        ('/forgot', AuthPage.forgot),
        ('/reset', AuthPage.reset),
      ])
        GoRoute(
          path: path,
          pageBuilder: (context, state) =>
              _page(context, state, AuthScreen(page, key: ValueKey(page))),
        ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => TravelShell(shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (_, state) => HomeScreen(
                  exploreTo: state.uri.queryParameters['exploreTo'],
                  exploreFrom: state.uri.queryParameters['exploreFrom'],
                  selection: state.uri.queryParameters['selection'],
                  initial: SearchCriteria.fromUri(
                    state.uri,
                    today: DateTime.now(),
                  ),
                ),
              ),
            ],
          ),
          for (final section in TravelSection.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/${section.name}',
                  name: section.name,
                  builder: (_, state) => switch (section) {
                    TravelSection.trips => TripsScreen(
                      key: ValueKey(state.uri.query),
                      cancelled:
                          state.uri.queryParameters['category'] == 'cancelled',
                    ),
                    TravelSection.explore => const ExploreScreen(),
                    TravelSection.saved => const SavedScreen(),
                    TravelSection.profile => const ProfileScreen(
                      ProfilePage.overview,
                    ),
                  },
                ),
              ],
            ),
        ],
      ),
      GoRoute(
        path: '/airports',
        name: 'airports',
        pageBuilder: (context, state) =>
            _page(context, state, const AirportsScreen()),
      ),
      GoRoute(
        path: '/search/results',
        name: 'flight-results',
        pageBuilder: (context, state) => _page(
          context,
          state,
          FlightResults(
            SearchCriteria.fromUri(state.uri, today: DateTime.now()),
          ),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
