# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

- Run app (attached device/emulator): `flutter run`
- Static analysis: `flutter analyze`
- All tests: `flutter test`
- Single test file: `flutter test test/application/tick_script_test.dart`
- Single test by name: `flutter test --plain-name "counts down"`
- Regenerate JSON serialization after editing any `@JsonSerializable` model:
  `dart run build_runner build --delete-conflicting-outputs`
- Build debug APK: `flutter build apk --debug`

The Homebrew Flutter cask supplies its own Dart. JDK is `openjdk@17` (Homebrew
formula). If Gradle can't find Java, point Flutter at it:
`flutter config --jdk-dir "$(brew --prefix openjdk@17)/libexec/openjdk.jdk/Contents/Home"`.

## Architecture: DDD layers + Transaction Script

The domain logic lives in **application-layer Transaction Scripts**, not in a rich
domain model. Models are plain data holders; each user action is one procedure.

Layers (`lib/`):
- `domain/` — data + enums only (`WorkoutPreset`, `IntervalBlock`, `Segment`,
  `WorkoutSession`). No behaviour beyond `copyWith`/JSON.
- `application/` — Transaction Scripts. `session/` holds the timer state machine
  (`compile`, `start`, `tick`, control scripts); `preset/` holds CRUD + the
  `PresetRepository` port.
- `infrastructure/` — imperative shell: `SharedPrefsPresetRepository`,
  `AudioAdapter`, the `flutter_foreground_task` service + notification.
- `presentation/` — Flutter widgets + Riverpod.

### The two invariants that hold the design together

1. **`tick(session) -> TickResult` is a pure function.** It returns the next
   immutable `WorkoutSession` plus a list of declarative `WorkoutEffect`s
   (`beepCountdown`, `beepTransition`, `beepFinish`, `updateNotification`). It
   NEVER plays audio or touches notifications. The same holds for the control
   scripts (`pauseResume`, `skipSegment`, `previousSegment`). This is why the
   whole timer is unit-testable with no Flutter/plugin mocks — see `test/`.

2. **Side effects run only in the infrastructure shell.** The foreground-service
   isolate (`WorkoutTaskHandler`) calls `tick` once per second, updates the
   notification, and forwards `{session, effects}` to the main isolate via
   `sendDataToMain`. The session is the single source of truth and lives in the
   service isolate; the UI (and audio) subscribe in the main isolate.

### Simple vs circuit presets

Both `WorkoutMode.simple` and `WorkoutMode.circuit` are flattened by
`compileWorkout(preset)` into one `List<Segment>`. Everything downstream (tick,
UI, notification) is mode-agnostic — only the compiler and the editor screen
know the difference. When changing what a workout plays, change the compiler.

### Theming + theme-bound sounds

Sounds are bound to the selected **theme**, never to an exercise. `tick` emits
abstract `WorkoutEffect`s (`countdown`=last 5s, `bigLoopStart/End`=whole workout,
`smallLoopStart/End`=each work interval); the main-isolate `AudioAdapter` maps
each to the current theme's `SoundPack` (asset paths). All themes currently use
`SoundPack.beeps()` placeholders. `AppThemeDef` (`lib/presentation/theme/`) bundles
Material colors + `PhaseColors` + `SoundPack` + optional `cardImage`/`backgroundVideo`
+ `immersive`/`locked` flags; `themeRegistry` is the source of truth. Selecting a
theme (persisted via `selectedThemeIdProvider`) recolors the whole app and, in
`main.dart`, pushes its `SoundPack` to the service via `setSoundPack`.

Immersive themes (VTuber, `demo_glass`) render the running screen over a video
(`VideoBackground`, falls back to gradient) with a phase-color wash on top. VTuber themes ship `locked: true` until their image/video/sound/color
assets are added; drop videos in `assets/videos/` and set `backgroundVideo`.

### Liquid glass: LiquidLens (`lib/third_party/liquid_lens/`, `shaders/`)

Glass comes from [LiquidLens](https://github.com/DevBehindYou/LiquidLens) (MIT),
vendored because its Flutter port is copy-in, not a package. **It is patched** —
upstream's shader does not refract at all as shipped (the engine overwrites its
size uniform). The patches are listed at the top of `liquid_glass.dart` and
`liquid_glass.frag`; keep them when updating. The important one: `_RefractionLayer`
resolves the pane's on-screen rect in physical pixels in `addToScene`, so the
lens stays glued to the pane during scrolls and route transitions.
Impeller-only; without it (including in `flutter test`) panes fall back to blur.
The GLES backend needs the y-flip in the shader; Vulkan must not have it.

`lib/presentation/theme/` builds on it:
- `glass.dart` — `Glass` (the one material), `GlassIconButton`,
  `GlassActionButton`, and `ContentCard`.
- `glass_background.dart` — `GlassScaffold` (floating toolbar, `dock`, `action`;
  scroll views must use the padding it passes to `bodyBuilder`) and
  `GlassBackground`, whose large discs exist so the glass has edges to bend.
- `glass_sheet.dart` — bottom sheets; use `confirmSheet` instead of dialogs.
- `design_tokens.dart` — spacing/radius/motion/text and brightness-aware
  `GlassColors`. Check the light theme on device after changing these.

**Glass is for floating controls, content goes on opaque `ContentCard`s.** Don't
stack glass on glass, and never use `Glass` per row of a list: each pane costs a
full backdrop pass.

The running screen forces a dark surface regardless of app theme, because its
backdrop is always the saturated phase color (`phaseGradient`).

### Session lifecycle in the UI

Leaving the running screen (back / chevron) does **not** stop the workout; the
home screen docks an `ActiveSessionBar` to return to it. Only ✕ + confirm, or
leaving a *finished* workout, stops the service. `activeSessionProvider` is null
exactly when no workout is on. The service outlives the UI, so `WorkoutService`
re-attaches on startup by sending `sync` — a paused session never ticks and would
otherwise stay invisible. A denied notification permission must not block
starting; only the notification controls are lost.

UI reads derive from `session_queries.dart` (pure): `overallProgress`,
`segmentProgress`, `elapsed/remainingTotalSeconds`, `nextSegment`,
`presetTotalSeconds`. Editor numbers use `StepperField` (+/- , 5s for durations,
1 for counts, long-press to repeat, tap value to type); `TimelineStrip` renders a
compiled `List<Segment>` as a proportional bar (needs `CrossAxisAlignment.stretch`
so the height-less bars don't collapse to 0px).

## Background execution notes (hard-won)

- Ticking must survive screen-off / app-backgrounded, so it runs in the
  foreground-service isolate — not a `Timer` in the UI. Don't move it to the UI.
- **Ticking is Stopwatch-gated, not per-event.** `onRepeatEvent` fires every
  250 ms but the plugin's cadence is unreliable (bursts after the process is
  throttled/backgrounded, and worse on emulators with unstable clocks). The
  handler accumulates a monotonic `Stopwatch` and applies exactly one `tick` per
  whole real second. Never assume one `onRepeatEvent` == one second.
- **Audio runs in the MAIN isolate, not the service isolate.** `audioplayers`
  needs a `ServicesBinding`, which the foreground-service background isolate does
  not have — constructing an `AudioPlayer` there throws at construction and the
  whole `TaskHandler` fails to install (symptom: notification shows but the timer
  never advances). So the handler only forwards `WorkoutEffect`s to the main
  isolate, where `AudioAdapter` plays them.
- Notification buttons (`pause`/`skip`/`prev`) route through
  `onNotificationButtonPressed`; their ids equal the `sendDataToTask` command
  ids, so both paths hit the same control script.

## Verifying on a device/emulator

`flutter run` tears down the app when it exits, which kills the foreground
service — so it cannot be used to test background persistence. To test the
background timer, install and launch standalone:
`flutter build apk --debug && adb install -r build/app/outputs/flutter-apk/app-debug.apk && adb shell monkey -p com.example.workout_timer 1`.
