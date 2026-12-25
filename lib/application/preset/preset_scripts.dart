import 'package:uuid/uuid.dart';

import '../../domain/workout_preset.dart';
import 'preset_repository.dart';

/// Preset CRUD Transaction Scripts. Each follows the same shape:
/// load-all → mutate the list → save-all → return the new list.
///
/// Kept as a class only to share the injected [repository] and [uuid]; each
/// method is an independent transaction script.
class PresetScripts {
  final PresetRepository repository;
  final Uuid _uuid;

  PresetScripts(this.repository, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  Future<List<WorkoutPreset>> list() => repository.loadAll();

  /// Create a new preset. If [preset] has an empty id, a fresh one is assigned.
  /// Returns the full updated list.
  Future<List<WorkoutPreset>> create(WorkoutPreset preset) async {
    _validate(preset);
    final all = await repository.loadAll();
    final withId =
        preset.id.isEmpty ? preset.copyWith(id: _uuid.v4()) : preset;
    final updated = [...all, withId];
    await repository.saveAll(updated);
    return updated;
  }

  /// Replace the preset with the same id. Throws [StateError] if not found.
  Future<List<WorkoutPreset>> update(WorkoutPreset preset) async {
    _validate(preset);
    final all = await repository.loadAll();
    final index = all.indexWhere((p) => p.id == preset.id);
    if (index < 0) {
      throw StateError('Preset ${preset.id} not found');
    }
    final updated = [...all]..[index] = preset;
    await repository.saveAll(updated);
    return updated;
  }

  Future<List<WorkoutPreset>> delete(String id) async {
    final all = await repository.loadAll();
    final updated = all.where((p) => p.id != id).toList();
    await repository.saveAll(updated);
    return updated;
  }

  /// Put a just-deleted preset back where it was (undo). [index] is clamped, so
  /// it is safe even if the list shrank in the meantime.
  Future<List<WorkoutPreset>> restore(WorkoutPreset preset, int index) async {
    final all = await repository.loadAll();
    if (all.any((p) => p.id == preset.id)) return all;
    final updated = [...all]..insert(index.clamp(0, all.length), preset);
    await repository.saveAll(updated);
    return updated;
  }

  /// Duplicate a preset, giving the copy a new id and a "（複本）" suffix.
  Future<List<WorkoutPreset>> duplicate(String id) async {
    final all = await repository.loadAll();
    final index = all.indexWhere((p) => p.id == id);
    if (index < 0) {
      throw StateError('Preset $id not found');
    }
    final source = all[index];
    final copy = source.copyWith(
      id: _uuid.v4(),
      name: '${source.name}（複本）',
    );
    final updated = [...all]..insert(index + 1, copy);
    await repository.saveAll(updated);
    return updated;
  }

  /// Reorder via drag-and-drop (indices from Flutter's ReorderableListView).
  Future<List<WorkoutPreset>> reorder(int oldIndex, int newIndex) async {
    final updated = moved(await repository.loadAll(), oldIndex, newIndex);
    await repository.saveAll(updated);
    return updated;
  }

  /// The list after a drag, without touching storage — lets the UI show the new
  /// order immediately while [reorder] persists it.
  static List<WorkoutPreset> moved(
      List<WorkoutPreset> presets, int oldIndex, int newIndex) {
    final all = [...presets];
    if (newIndex > oldIndex) newIndex -= 1;
    all.insert(newIndex, all.removeAt(oldIndex));
    return all;
  }

  void _validate(WorkoutPreset preset) {
    if (preset.name.trim().isEmpty) {
      throw ArgumentError('名稱不可空白');
    }
    switch (preset.mode) {
      case WorkoutMode.simple:
        if (preset.workSeconds < 1) throw ArgumentError('運動時間需 ≥ 1 秒');
        if (preset.sets < 1) throw ArgumentError('組數需 ≥ 1');
        break;
      case WorkoutMode.circuit:
        if (preset.blocks.isEmpty) throw ArgumentError('循環至少需一個區塊');
        if (preset.blocks.any((b) => b.workSeconds < 1)) {
          throw ArgumentError('每個區塊運動時間需 ≥ 1 秒');
        }
        if (preset.repeat < 1) throw ArgumentError('循環次數需 ≥ 1');
        break;
    }
  }
}
