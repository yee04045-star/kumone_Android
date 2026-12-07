/// Accepts one completion per loaded, started audio source.
/// Pausing a completed player can emit completed again before its next source
/// loads. Such state updates must not consume another queue item.
class PlaybackCompletionGate {
  bool _armed = false;

  void beginLoad() => _armed = false;

  void started() => _armed = true;

  bool complete() {
    if (!_armed) return false;
    _armed = false;
    return true;
  }
}
