import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/travel_preferences.dart';
import '../../features/auth/application/session_provider.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../features/booking/application/booking_controller.dart';
import '../../features/booking/data/booking_repository.dart';
import '../../features/payment/data/payment_repository.dart';
import '../../features/profile/data/travel_library.dart';

final preferencesProvider = Provider<TravelPreferences>(
  (ref) => throw StateError('Bootstrap must supply preferences'),
);
final entryProvider = Provider<EntryState>((ref) {
  final state = EntryState(
    ref.watch(sessionRepositoryProvider),
    ref.watch(preferencesProvider),
  );
  var owner = state.owner;
  state.addListener(() {
    if (!state.admitted || state.owner != owner) {
      ref.invalidate(bookingProvider);
      ref.invalidate(savedTravellersProvider);
      ref.invalidate(ticketProvider);
      ref.invalidate(latestTicketProvider);
      ref.invalidate(tripsProvider);
      ref.invalidate(savedOptionsProvider);
      ref.invalidate(travellersListProvider);
      ref.invalidate(profileProvider);
    }
    owner = state.owner;
  });
  ref.onDispose(state.dispose);
  return state;
});

class EntryState extends ChangeNotifier {
  EntryState(this.repository, this.preferences) : access = repository.current {
    subscription = repository.changes.listen(
      (next) {
        access = next;
        if (next != AccessState.localDemo) demoEntered = false;
        notifyListeners();
      },
      onError: (Object error) {
        access = AccessState.signedOut;
        demoEntered = false;
        notifyListeners();
      },
    );
  }
  final SessionRepository repository;
  final TravelPreferences preferences;
  late final StreamSubscription<AccessState> subscription;
  AccessState access;
  bool opened = false, demoEntered = false;
  bool get demo =>
      repository is! AccountRepository && access == AccessState.localDemo;
  bool get admitted => access == AccessState.signedIn || (demo && demoEntered);
  AccountRepository? get account =>
      repository is AccountRepository ? repository as AccountRepository : null;
  String get owner => account?.userId ?? 'demo';
  void finishSplash() {
    opened = true;
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    await preferences.completeOnboarding();
    notifyListeners();
  }

  void enterDemo() {
    if (demo) {
      demoEntered = true;
      notifyListeners();
    }
  }

  Future<void> leave() async {
    if (demo) {
      demoEntered = false;
      notifyListeners();
    } else {
      await account?.signOut();
    }
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }
}
