import 'package:audioplayers/audioplayers.dart';

enum SfxEvent {
  hit('audio/hit.wav'),
  heavyHit('audio/heavy_hit.wav'),
  parry('audio/parry.wav'),
  block('audio/block.wav'),
  guardBreak('audio/guard_break.wav'),
  swoosh('audio/swoosh.wav'),
  gateSlam('audio/gate_slam.wav'),
  bow('audio/bow.wav'),
  victory('audio/victory.wav');

  const SfxEvent(this.assetPath);
  final String assetPath;
}

/// Lightweight SFX manager with mute control and safe no-op in headless/test runs.
class SoundController {
  SoundController({this.enabled = true, this.headless = false});

  bool enabled;
  final bool headless;
  AudioPlayer? _player;

  void setEnabled(bool value) {
    enabled = value;
  }

  Future<void> play(SfxEvent event, {double volume = 0.85}) async {
    if (!enabled || headless) return;
    try {
      _player ??= AudioPlayer();
      await _player!.play(AssetSource(event.assetPath), volume: volume);
    } catch (_) {
      // Ignore audio platform errors in headless or unsupported test environments.
    }
  }

  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}
