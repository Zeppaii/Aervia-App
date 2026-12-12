import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/router/entry_state.dart';
import '../../../core/services/travel_preferences.dart';
import '../domain/search_criteria.dart';

abstract interface class SearchHistory {
  Future<List<SearchCriteria>> recent(String owner);
  Future<void> save(String owner, SearchCriteria criteria);
}

class LocalSearchHistory implements SearchHistory {
  LocalSearchHistory(this.preferences);
  final TravelPreferences preferences;
  @override
  Future<List<SearchCriteria>> recent(String owner) async =>
      preferences.recent(owner);
  @override
  Future<void> save(String owner, SearchCriteria criteria) async {
    if (!await preferences.remember(owner, criteria)) {
      throw StateError('History write failed');
    }
  }
}

class SupabaseSearchHistory implements SearchHistory {
  SupabaseSearchHistory(this.client);
  final SupabaseClient client;
  @override
  Future<List<SearchCriteria>> recent(String owner) async {
    final today = travelDay(DateTime.now());
    final rows = await client
        .from('search_history')
        .select(
          'origin,destination,departure_date,return_date,passenger_count,cabin',
        )
        .eq('user_id', owner)
        .gte('departure_date', calendarDate(today))
        .order('created_at', ascending: false)
        .limit(20);
    final unique = <String, SearchCriteria>{};
    for (final row in rows) {
      final uri = Uri(
        queryParameters: {
          'from': row['origin'] as String,
          'to': row['destination'] as String,
          'depart': row['departure_date'] as String,
          if (row['return_date'] != null)
            'return': row['return_date'] as String,
          'pax': row['passenger_count'].toString(),
          'cabin': row['cabin'] as String,
        },
      );
      final criteria = SearchCriteria.fromUri(uri, today: today);
      if (criteria != null) {
        unique.putIfAbsent(criteria.uri.toString(), () => criteria);
      }
      if (unique.length == 4) break;
    }
    return unique.values.toList();
  }

  @override
  Future<void> save(String owner, SearchCriteria criteria) async {
    await client.from('search_history').insert({
      'user_id': owner,
      'origin': criteria.origin,
      'destination': criteria.destination,
      'departure_date': calendarDate(criteria.departure),
      'return_date': criteria.returnDate == null
          ? null
          : calendarDate(criteria.returnDate!),
      'passenger_count': criteria.passengers,
      'cabin': criteria.cabin.name,
    });
  }
}

final searchHistoryProvider = Provider<SearchHistory>(
  (ref) => LocalSearchHistory(ref.watch(preferencesProvider)),
);
final recentSearchesProvider = FutureProvider.autoDispose
    .family<List<SearchCriteria>, String>(
      (ref, owner) => ref.watch(searchHistoryProvider).recent(owner),
      retry: (_, _) => null,
    );
