import 'package:audioplayers/audioplayers.dart';

import '../application/session/tick_script.dart';
import 'sound_pack.dart';

/// Imperative shell for sound. Maps declarative [WorkoutEffect]s to the current
/// theme's [SoundPack] and plays them. Lives in the MAIN isolate (where a
/// ServicesBinding exists); the foreground-service isolate forwards effects here
/// rather than playing audio itself.
///
/// One [AudioPlayer] is created per distinct asset in the active pack (players
/// are keyed by asset path so shared assets reuse a player). Call [setPack] to
/// switch sounds when the theme changes.
class AudioAdapter {
  SoundPack _pack = const SoundPack.beeps();
  final Map<String, AudioPlayer> _players = {};
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    await _loadPlayers(_pack);
    _ready = true;
  }

  /// Swap to a new pack (e.g. on theme change). No-op if identical.
  Future<void> setPack(SoundPack pack) async {
    if (_ready && pack == _pack) return;
    _pack = pack;
    if (_ready) await _loadPlayers(pack);
  }

  Future<void> _loadPlayers(SoundPack pack) async {
    await _disposePlayers();
    for (final asset in pack.assets) {
      final player = AudioPlayer(playerId: 'sfx_${asset.hashCode}');
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setPlayerMode(PlayerMode.lowLatency);
      // The default context takes audio focus, which pauses the user's music.
      await player.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build());
      await player.setSource(AssetSource(asset));
      _players[asset] = player;
    }
  }

  Future<void> handle(List<WorkoutEffect> effects) async {
    if (!_ready) await init();
    for (final asset in _pack.assetsFor(effects)) {
      final player = _players[asset];
      if (player != null) await _replay(player);
    }
  }

  Future<void> _replay(AudioPlayer player) async {
    await player.stop();
    await player.resume();
  }

  Future<void> _disposePlayers() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
  }

  Future<void> dispose() => _disposePlayers();
}
