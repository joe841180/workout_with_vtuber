import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../application/preset/preset_repository.dart';
import '../domain/workout_preset.dart';

/// JSON-over-SharedPreferences implementation of [PresetRepository]. The whole
/// preset list is stored as one JSON array string under [_key] — the data
/// volume is tiny (a handful of presets) so this avoids a native DB.
class SharedPrefsPresetRepository implements PresetRepository {
  static const _key = 'workout_presets_v1';

  final SharedPreferences _prefs;

  SharedPrefsPresetRepository(this._prefs);

  @override
  Future<List<WorkoutPreset>> loadAll() async {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => WorkoutPreset.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveAll(List<WorkoutPreset> presets) async {
    final raw = jsonEncode(presets.map((p) => p.toJson()).toList());
    await _prefs.setString(_key, raw);
  }

  /// Persist [defaults] only on the very first launch (when the storage key has
  /// never been written). Deleting all presets later does NOT re-seed, because
  /// the key still exists holding an empty list.
  Future<void> seedIfNeverInitialized(List<WorkoutPreset> defaults) async {
    if (_prefs.containsKey(_key)) return;
    await saveAll(defaults);
  }
}
