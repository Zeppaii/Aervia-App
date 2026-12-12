import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/router/entry_state.dart';
import '../../booking/domain/booking_draft.dart';
import '../../flight_search/domain/flight.dart';
import '../../flight_search/domain/search_criteria.dart';

typedef PersonalProfile = ({
  String name,
  String contact,
  String? additionalPhone,
});
typedef SavedTraveller = ({String id, Traveller person});

class SavedOption {
  SavedOption(
    this.id,
    this.cabin,
    this.origin,
    this.destination,
    this.airline,
    this.number,
    this.day,
    this.departure,
  );
  factory SavedOption.fromFlight(ScheduledFlight f) => SavedOption(
    f.id,
    f.cabin,
    f.origin,
    f.destination,
    f.airline,
    f.number,
    travelDay(f.departLocal),
    f.departure,
  );
  factory SavedOption.fromJson(Map<String, dynamic> j) => SavedOption(
    j['flight_id'],
    Cabin.values.byName(j['cabin']),
    j['origin'],
    j['destination'],
    j['airline'],
    j['number'],
    DateTime.parse(j['day']),
    DateTime.parse(j['departs_at']).toUtc(),
  );
  final String id, origin, destination, airline, number;
  final Cabin cabin;
  final DateTime day, departure;
  String get key => '${cabin.name}:$id';
  Map<String, dynamic> get json => {
    'flight_id': id,
    'cabin': cabin.name,
    'origin': origin,
    'destination': destination,
    'airline': airline,
    'number': number,
    'day': calendarDate(day),
    'departs_at': departure.toUtc().toIso8601String(),
  };
}

abstract interface class TravelLibrary {
  Future<PersonalProfile> profile();
  Future<void> rename(String name);
  Future<List<SavedTraveller>> travellers();
  Future<void> putTraveller(String id, Traveller person);
  Future<void> deleteTraveller(String id);
  Future<List<SavedOption>> saved();
  Future<void> saveOption(SavedOption item, bool keep);
}

void validateProfileName(String name) {
  if (name.trim().length < 2 || name.trim().length > 80) {
    throw const FormatException('Gunakan 2–80 karakter.');
  }
}

Map<String, dynamic> _person(Traveller p) {
  if (!p.valid) throw const FormatException('Periksa nama dan tanggal lahir.');
  return {'full_name': p.name.trim(), 'birth_date': calendarDate(p.birth!)};
}

SavedTraveller _traveller(Map<String, dynamic> j) => (
  id: j['id'] as String,
  person: Traveller(
    name: j['full_name'],
    birth: DateTime.parse(j['birth_date']),
  ),
);

class LocalLibrary implements TravelLibrary {
  LocalLibrary({this.vault});
  final FlutterSecureStorage? vault;
  static const prefix = 'aervia.demo.library.v1.';
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();
  Future<void> _write(String key, String value) async {
    if (!await (await _prefs).setString('$prefix$key', value)) {
      throw StateError('Write failed');
    }
  }

  @override
  Future<PersonalProfile> profile() async => (
    name: (await _prefs).getString('${prefix}name') ?? 'Penjelajah demo',
    contact: 'demo@aervia.example',
    additionalPhone: null,
  );
  @override
  Future<void> rename(String name) async {
    validateProfileName(name);
    await _write('name', name.trim());
  }

  @override
  Future<List<SavedTraveller>> travellers() async {
    final raw = vault == null
        ? (await _prefs).getString('${prefix}travellers')
        : await vault!.read(key: '${prefix}travellers');
    return [for (final j in jsonDecode(raw ?? '[]')) _traveller(j)];
  }

  Future<void> _changeTraveller(String id, Traveller? p) async {
    final rows = [
      for (final t in await travellers())
        if (t.id != id) {'id': t.id, ..._person(t.person)},
      if (p != null) {'id': id, ..._person(p)},
    ];
    final value = jsonEncode(rows);
    if (vault != null) {
      await vault!.write(key: '${prefix}travellers', value: value);
    } else {
      await _write('travellers', value);
    }
  }

  Future<void> _tail = Future.value();
  Future<void> _serialize(Future<void> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  @override
  Future<void> putTraveller(String id, Traveller p) =>
      _serialize(() => _changeTraveller(id, p));
  @override
  Future<void> deleteTraveller(String id) =>
      _serialize(() => _changeTraveller(id, null));
  @override
  Future<List<SavedOption>> saved() async {
    final p = await _prefs;
    return [
      for (final key in p.getKeys().where(
        (k) => k.startsWith('${prefix}saved.'),
      ))
        SavedOption.fromJson(jsonDecode(p.getString(key)!)),
    ];
  }

  @override
  Future<void> saveOption(SavedOption item, bool keep) async {
    final key = 'saved.${item.key}';
    if (keep) {
      await _write(key, jsonEncode(item.json));
    } else if (!await (await _prefs).remove('$prefix$key')) {
      throw StateError('Remove failed');
    }
  }
}

class ConnectedLibrary implements TravelLibrary {
  ConnectedLibrary(this.client);
  final SupabaseClient client;
  User get user =>
      client.auth.currentUser ?? (throw StateError('Session required'));
  @override
  Future<PersonalProfile> profile() async {
    final u = user,
        row = await client
            .from('profiles')
            .select('display_name')
            .eq('id', u.id)
            .single();
    return (
      name:
          (row['display_name'] ??
                  u.userMetadata?['full_name'] ??
                  'Penjelajah Aervia')
              as String,
      additionalPhone: (u.email ?? '').isNotEmpty && (u.phone ?? '').isNotEmpty
          ? u.phone
          : null,
      contact: (u.email ?? '').isNotEmpty ? u.email! : u.phone ?? '',
    );
  }

  @override
  Future<void> rename(String name) async {
    validateProfileName(name);
    await client
        .from('profiles')
        .update({'display_name': name.trim()})
        .eq('id', user.id)
        .select('id')
        .single();
  }

  @override
  Future<List<SavedTraveller>> travellers() async => [
    for (final row
        in await client
            .from('travellers')
            .select('id,full_name,birth_date')
            .eq('user_id', user.id)
            .order('full_name'))
      _traveller(row),
  ];
  @override
  Future<void> putTraveller(String id, Traveller p) async {
    await client.from('travellers').upsert({
      'id': id,
      'user_id': user.id,
      ..._person(p),
    });
  }

  @override
  Future<void> deleteTraveller(String id) async {
    await client
        .from('travellers')
        .delete()
        .eq('user_id', user.id)
        .eq('id', id);
  }

  @override
  Future<List<SavedOption>> saved() async {
    final result = <SavedOption>[], owner = user.id;
    for (var offset = 0; ; offset += 100) {
      final rows = await client
          .from('saved_flight_routes')
          .select()
          .eq('user_id', owner)
          .order('flight_id')
          .order('cabin')
          .range(offset, offset + 99);
      result.addAll(rows.map(SavedOption.fromJson));
      if (rows.length < 100) return result;
    }
  }

  @override
  Future<void> saveOption(SavedOption item, bool keep) async {
    final key = {
      'user_id': user.id,
      'flight_id': item.id,
      'cabin': item.cabin.name,
    };
    if (keep) {
      await client
          .from('saved_flights')
          .upsert(
            key,
            onConflict: 'user_id,flight_id,cabin',
            ignoreDuplicates: true,
          );
    } else {
      await client.from('saved_flights').delete().match(key);
    }
  }
}

final libraryProvider = Provider<TravelLibrary>((_) => LocalLibrary());
final profileProvider = FutureProvider.autoDispose<PersonalProfile>(
  (ref) => ref.watch(libraryProvider).profile(),
  retry: (_, _) => null,
);
final travellersListProvider = FutureProvider.autoDispose<List<SavedTraveller>>(
  (ref) => ref.watch(libraryProvider).travellers(),
  retry: (_, _) => null,
);
final savedOptionsProvider = FutureProvider<List<SavedOption>>(
  (ref) => ref.watch(libraryProvider).saved(),
  retry: (_, _) => null,
);
final appearanceProvider = NotifierProvider<Appearance, ThemeMode>(
  Appearance.new,
);

class Appearance extends Notifier<ThemeMode> {
  @override
  ThemeMode build() =>
      ThemeMode.values
          .where(
            (m) =>
                m.name ==
                ref
                    .watch(preferencesProvider)
                    .store
                    .getString('aervia.appearance'),
          )
          .firstOrNull ??
      ThemeMode.system;
  Future<void> choose(ThemeMode mode) async {
    if (!await ref
        .read(preferencesProvider)
        .store
        .setString('aervia.appearance', mode.name)) {
      throw StateError('Write failed');
    }
    if (ref.mounted) state = mode;
  }
}
