import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../application/preset/preset_repository.dart';
import '../application/preset/preset_scripts.dart';
import '../application/session/start_workout_script.dart';
import '../domain/workout_preset.dart';
import '../domain/workout_session.dart';
import '../infrastructure/preset_repository_impl.dart';
import '../infrastructure/workout_service.dart';

/// Overridden in main() once SharedPreferences has loaded.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

final presetRepositoryProvider = Provider<PresetRepository>((ref) {
  return SharedPrefsPresetRepository(ref.watch(sharedPreferencesProvider));
});

final presetScriptsProvider = Provider<PresetScripts>((ref) {
  return PresetScripts(ref.watch(presetRepositoryProvider));
});

/// Single long-lived facade over the foreground service.
final workoutServiceProvider = Provider<WorkoutService>((ref) {
  final service = WorkoutService()..init();
  ref.onDispose(service.dispose);
  return service;
});

/// Live session snapshots from the running foreground service.
final sessionStreamProvider = StreamProvider<WorkoutSession>((ref) {
  return ref.watch(workoutServiceProvider).sessions;
});

/// The list of saved presets, backed by the CRUD Transaction Scripts.
final presetListProvider =
    AsyncNotifierProvider<PresetListNotifier, List<WorkoutPreset>>(
  PresetListNotifier.new,
);

class PresetListNotifier extends AsyncNotifier<List<WorkoutPreset>> {
  PresetScripts get _scripts => ref.read(presetScriptsProvider);

  @override
  Future<List<WorkoutPreset>> build() => _scripts.list();

  Future<void> _run(Future<List<WorkoutPreset>> Function() action) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(action);
  }

  Future<void> create(WorkoutPreset preset) => _run(() => _scripts.create(preset));

  // Named `save` (not `update`) to avoid clashing with AsyncNotifier.update.
  Future<void> save(WorkoutPreset preset) => _run(() => _scripts.update(preset));

  Future<void> delete(String id) => _run(() => _scripts.delete(id));

  Future<void> duplicate(String id) => _run(() => _scripts.duplicate(id));

  Future<void> reorder(int oldIndex, int newIndex) =>
      _run(() => _scripts.reorder(oldIndex, newIndex));
}

/// Convenience: compile + start a workout from a preset via the service.
/// Returns false if notification permission was denied.
Future<bool> startWorkoutFromPreset(WidgetRef ref, WorkoutPreset preset) async {
  final service = ref.read(workoutServiceProvider);
  final granted = await service.ensurePermissions();
  if (!granted) return false;
  final session = startWorkout(preset); // pure script from start_workout_script
  await service.start(session);
  return true;
}
