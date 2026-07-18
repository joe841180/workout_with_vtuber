import '../../domain/workout_preset.dart';

/// Port (interface) for preset persistence. The concrete implementation lives
/// in infrastructure/ (JSON over shared_preferences). Transaction Scripts depend
/// on this abstraction, not the storage detail.
abstract class PresetRepository {
  Future<List<WorkoutPreset>> loadAll();
  Future<void> saveAll(List<WorkoutPreset> presets);
}
