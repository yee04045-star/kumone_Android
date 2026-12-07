import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/core/player/playback_completion_gate.dart';

void main() {
  test('completed pause notifications cannot advance the next source twice', () {
    final gate = PlaybackCompletionGate();
    expect(gate.complete(), isFalse);
    gate.started();
    expect(gate.complete(), isTrue);
    // pause() changes playing but keeps processingState == completed.
    expect(gate.complete(), isFalse);
    gate.beginLoad();
    expect(gate.complete(), isFalse);
    gate.started();
    expect(gate.complete(), isTrue);
  });

  for (final action in ['insert next', 'reorder next']) {
    test('$action survives duplicate completion during source loading', () {
      final gate = PlaybackCompletionGate()..started();
      final upcoming = [2, 3];
      if (action == 'insert next') {
        upcoming.insert(0, 4);
      } else {
        upcoming.insert(0, upcoming.removeLast());
      }
      final expected = upcoming.first;
      var current = 1;
      void completed() {
        if (gate.complete()) {
          current = upcoming.removeAt(0);
          gate.beginLoad();
        }
      }
      completed();
      completed();
      expect(current, expected);
      expect(upcoming.first, 2);
    });
  }

  test('manual skip disarms old completion until replacement source is loaded', () {
    final gate = PlaybackCompletionGate()..started();
    gate.beginLoad();
    expect(gate.complete(), isFalse);
    gate.started();
    expect(gate.complete(), isTrue);
  });
}
