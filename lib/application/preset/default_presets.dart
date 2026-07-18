import 'package:uuid/uuid.dart';

import '../../domain/interval_block.dart';
import '../../domain/workout_preset.dart';

/// Example presets seeded on the very first launch so the app isn't empty and
/// the user can see both a simple and a circuit configuration.
List<WorkoutPreset> defaultPresets() {
  const uuid = Uuid();
  return [
    WorkoutPreset(
      id: uuid.v4(),
      name: 'Tabata 腹肌',
      mode: WorkoutMode.simple,
      prepSeconds: 5,
      workSeconds: 20,
      restSeconds: 10,
      sets: 8,
    ),
    WorkoutPreset(
      id: uuid.v4(),
      name: '全身循環',
      mode: WorkoutMode.circuit,
      prepSeconds: 5,
      repeat: 3,
      blocks: const [
        IntervalBlock(name: '深蹲', workSeconds: 40, restSeconds: 20),
        IntervalBlock(name: '伏地挺身', workSeconds: 30, restSeconds: 20),
        IntervalBlock(name: '棒式', workSeconds: 45, restSeconds: 20),
      ],
    ),
  ];
}
