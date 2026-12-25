import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:workout_timer/application/preset/preset_repository.dart';
import 'package:workout_timer/application/preset/preset_scripts.dart';
import 'package:workout_timer/domain/workout_preset.dart';

class InMemoryPresetRepository implements PresetRepository {
  List<WorkoutPreset> _data = [];

  @override
  Future<List<WorkoutPreset>> loadAll() async => List.of(_data);

  @override
  Future<void> saveAll(List<WorkoutPreset> presets) async =>
      _data = List.of(presets);
}

WorkoutPreset simple(String name, {String id = ''}) => WorkoutPreset(
      id: id,
      name: name,
      mode: WorkoutMode.simple,
      workSeconds: 30,
      restSeconds: 15,
      sets: 5,
    );

void main() {
  late InMemoryPresetRepository repo;
  late PresetScripts scripts;

  setUp(() {
    repo = InMemoryPresetRepository();
    scripts = PresetScripts(repo, uuid: const Uuid());
  });

  test('create assigns an id and persists', () async {
    final list = await scripts.create(simple('深蹲'));
    expect(list, hasLength(1));
    expect(list.first.id, isNotEmpty);
    expect(await repo.loadAll(), hasLength(1));
  });

  test('create rejects blank name', () async {
    expect(() => scripts.create(simple('  ')), throwsArgumentError);
  });

  test('update replaces by id', () async {
    var list = await scripts.create(simple('深蹲'));
    final edited = list.first.copyWith(name: '深蹲 v2');
    list = await scripts.update(edited);
    expect(list.first.name, '深蹲 v2');
  });

  test('duplicate inserts a copy with new id after the original', () async {
    var list = await scripts.create(simple('深蹲'));
    final id = list.first.id;
    list = await scripts.duplicate(id);
    expect(list, hasLength(2));
    expect(list[1].id, isNot(id));
    expect(list[1].name, contains('複本'));
  });

  test('delete removes by id', () async {
    var list = await scripts.create(simple('深蹲'));
    list = await scripts.delete(list.first.id);
    expect(list, isEmpty);
  });

  test('reorder moves an item', () async {
    await scripts.create(simple('A'));
    await scripts.create(simple('B'));
    final list = await scripts.reorder(0, 2); // move A after B
    expect(list.map((p) => p.name).toList(), ['B', 'A']);
  });

  test('restore puts a deleted preset back at its old position', () async {
    await scripts.create(simple('A'));
    var list = await scripts.create(simple('B'));
    final a = list.first;
    await scripts.delete(a.id);
    list = await scripts.restore(a, 0);
    expect(list.map((p) => p.name).toList(), ['A', 'B']);
    expect(list.first.id, a.id);
  });

  test('restore clamps the index and ignores a preset that still exists',
      () async {
    final a = (await scripts.create(simple('A'))).first;
    expect(await scripts.restore(a, 0), hasLength(1));
    await scripts.delete(a.id);
    expect(await scripts.restore(a, 9), hasLength(1));
  });
}
