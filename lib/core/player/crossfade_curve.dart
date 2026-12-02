import 'dart:math' as math;

// Equal-power envelope, following miniaudio_player's MIT-licensed
// InternalCrossfadeController.computeVolumes. See THIRD_PARTY_NOTICES.md and third_party/licenses/MINIAUDIO_PLAYER_MIT.txt.
(double, double) crossfadeGains(double progress, double volume) {
  final t = progress.clamp(0.0, 1.0);
  // Smoothstep makes the envelope slope zero at both ends. The sin/cos
  // mapping still preserves equal power for uncorrelated tracks.
  final eased = t * t * (3 - 2 * t);
  final angle = eased * math.pi / 2;
  return (math.cos(angle) * volume, math.sin(angle) * volume);
}
