import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A sound the player can choose to hear for the length of a run.
class RunSoundDef {
  const RunSoundDef(this.id, this.label, this.credit, this.licence);
  final String id;
  final String label;

  /// Pixabay content licence: free to use in an app, no attribution
  /// required. Credited under Settings anyway, as the camp music is.
  final String credit;

  /// The full entry on the Open-source licenses page.
  final String licence;
}

/// The choices, in the order dispatch lists them. Each plays from
/// assets/sounds/<id>.m4a (or .mp3, or .wav): a sound only appears once its
/// file is in the bundle, so the feature ships hidden until there is
/// something to hear.
const kRunSounds = [
  RunSoundDef(
      'rain',
      'Rain',
      'Rain by Eryliaa from Pixabay',
      '"Gentle Rain for Relaxation" by Eryliaa, from Pixabay.\n'
          'https://pixabay.com/users/eryliaa-50095874/\n\n'
          'Used under the Pixabay Content License: '
          'https://pixabay.com/service/license-summary/'),
  // Trimmed, looped and levelled from the original:
  // docs/design/run-sounds.md.
  RunSoundDef(
      'campfire',
      'Campfire',
      'Campfire by Mikhail (soundsforyou) from Pixabay',
      '"Campfire Crackling" by Mikhail (soundsforyou), from Pixabay.\n'
          'https://pixabay.com/users/soundsforyou-4861230/\n\n'
          'Trimmed and looped for Telos.\n\n'
          'Used under the Pixabay Content License: '
          'https://pixabay.com/service/license-summary/'),
];

/// Entries for the Open-source licenses page: one per sound that is in the
/// app, so a sound without its file is not credited.
Stream<LicenseEntry> runSoundLicences(RunSound sounds) async* {
  final present = await sounds.available();
  for (final s in kRunSounds) {
    if (present.contains(s.id)) {
      yield LicenseEntryWithLineBreaks(['${s.label} sound'], s.licence);
    }
  }
}

RunSoundDef? runSoundById(String? id) {
  for (final s in kRunSounds) {
    if (s.id == id) return s;
  }
  return null;
}

/// Ambient sound for the length of a run. Unlike the camp music, it keeps
/// playing once Telos is closed and the phone is locked: it is what the
/// player hears while they work, so it has to outlast the app. It ends on its
/// own when the run is due home, whether or not Telos is opened again.
abstract class RunSound {
  /// The ids from [kRunSounds] whose recordings are in the bundle.
  Future<Set<String>> available();

  /// Starts [id] on a loop, fading in, and fades it out at [until].
  Future<void> start(String id, {required DateTime until});

  /// Stops whatever is playing. Safe to call when nothing is.
  Future<void> stop();
}

/// Used in tests and on platforms without audio.
class NoopRunSound implements RunSound {
  @override
  Future<Set<String>> available() async => const {};

  @override
  Future<void> start(String id, {required DateTime until}) async {}

  @override
  Future<void> stop() async {}
}

class SystemRunSound implements RunSound {
  SystemRunSound([AudioPlayer? player]) : _player = player;

  static const _extensions = ['m4a', 'mp3', 'wav'];

  /// A bed under the work, not a performance. Lower than the camp music,
  /// because it plays for the whole run rather than a minute at camp.
  static const double volume = 0.28;
  static const fadeIn = Duration(seconds: 4);
  static const fadeOut = Duration(seconds: 6);
  static const _tick = Duration(milliseconds: 100);

  AudioPlayer? _player;
  Map<String, String>? _files;
  Timer? _fade;
  Timer? _end;
  double _level = 0;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Playback rather than the camp music's ambient session: ambient audio is
  /// silenced by the screen locking, and locking the phone is the point.
  /// Mixed with others, so a podcast or playlist the player starts still
  /// plays, with the rain underneath. Needs UIBackgroundModes audio.
  static AudioContext get _context => AudioContext(
        android: const AudioContextAndroid(
          usageType: AndroidUsageType.media,
          contentType: AndroidContentType.music,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextConfig(
          route: AudioContextConfigRoute.system,
          respectSilence: false,
          stayAwake: false,
          focus: AudioContextConfigFocus.mixWithOthers,
        ).buildIOS(),
      );

  /// asset path relative to assets/, as AssetSource wants it, by sound id.
  Future<Map<String, String>> _resolve() async {
    if (_files != null) return _files!;
    final files = <String, String>{};
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      for (final s in kRunSounds) {
        for (final ext in _extensions) {
          final path = 'assets/sounds/${s.id}.$ext';
          if (assets.contains(path)) {
            files[s.id] = path.substring('assets/'.length);
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('Run sounds unavailable: $e');
    }
    return _files = files;
  }

  @override
  Future<Set<String>> available() async {
    if (!_supported) return const {};
    return (await _resolve()).keys.toSet();
  }

  @override
  Future<void> start(String id, {required DateTime until}) async {
    if (!_supported) return;
    final file = (await _resolve())[id];
    final left = until.difference(DateTime.now());
    if (file == null || left <= Duration.zero) return;
    await _halt();
    try {
      final player = _player ??= AudioPlayer();
      await player.setAudioContext(_context);
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(0);
      await player.setSource(AssetSource(file));
      await player.resume();
      _rampTo(1, fadeIn);
      // The fade-out finishes as the squad is due, not after it.
      final fadeAt = left - fadeOut;
      _end = Timer(fadeAt.isNegative ? Duration.zero : fadeAt,
          () => _rampTo(0, fadeOut, then: _halt));
    } catch (e) {
      // Sound is a courtesy. A codec or session failure never reaches the
      // run, which goes out and comes home all the same.
      debugPrint('Run sound unavailable: $e');
      await _halt();
    }
  }

  @override
  Future<void> stop() async {
    if (!_supported) return;
    await _halt();
  }

  Future<void> _halt() async {
    _end?.cancel();
    _end = null;
    _fade?.cancel();
    _fade = null;
    _level = 0;
    try {
      await _player?.stop();
    } catch (e) {
      debugPrint('Run sound stop failed: $e');
    }
  }

  void _rampTo(double target, Duration over,
      {Future<void> Function()? then}) {
    _fade?.cancel();
    final up = target > _level;
    final step = _tick.inMicroseconds / over.inMicroseconds;
    _fade = Timer.periodic(_tick, (timer) async {
      _level = up
          ? (_level + step).clamp(0.0, target)
          : (_level - step).clamp(target, 1.0);
      final done = _level == target;
      if (done) {
        timer.cancel();
        _fade = null;
      }
      try {
        await _player?.setVolume(volume * _level * _level);
      } catch (e) {
        debugPrint('Run sound fade failed: $e');
      }
      if (done && then != null) await then();
    });
  }
}
