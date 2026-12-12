import 'package:shared_preferences/shared_preferences.dart';

import '../../features/flight_search/domain/search_criteria.dart';

class TravelPreferences {
  TravelPreferences(this.store);
  final SharedPreferences store;
  bool get onboarded => store.getBool('aervia.onboarded') ?? false;
  Future<void> completeOnboarding() async {
    if (!await store.setBool('aervia.onboarded', true)) {
      throw StateError('Preference write failed');
    }
  }

  List<SearchCriteria> recent(String owner) {
    final raw = store.getStringList('aervia.search.$owner') ?? [];
    return [
      for (final item in raw)
        if (Uri.tryParse(item) case final uri?)
          ?SearchCriteria.fromUri(uri, today: DateTime.now()),
    ];
  }

  Future<bool> remember(String owner, SearchCriteria criteria) {
    final latest = criteria.uri.toString();
    final items = {
      latest,
      ...recent(owner).map((e) => e.uri.toString()),
    }.take(4).toList();
    return store.setStringList('aervia.search.$owner', items);
  }
}
