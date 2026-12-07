import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/core/models/models.dart';
import 'package:kumone_flutter/ui/widgets/common.dart';

void main() {
  Track song(List<int> ids) => Track.fromJson({
    'id': 1, 'name': 'song',
    'ar': [for (final id in ids) {'id': id, 'name': 'Artist $id'}],
    'al': {'id': 1, 'name': 'album'},
  });
  test('exclude current artist before limiting collaborators to three', () {
    final menu = TrackActionMenu(track: song([1, 2, 3, 4, 5]), excludedArtistId: 1);
    expect(menu.menuArtists.map((a) => a.id), [2, 3, 4]);
    expect(TrackActionMenu(track: song([1]), excludedArtistId: 1).menuArtists, isEmpty);
    expect(TrackActionMenu(track: song([2, 1]), excludedArtistId: 1)
        .menuArtists.map((a) => a.id), [2]);
    expect(TrackActionMenu(track: song([1, 2, 3, 4]))
        .menuArtists.map((a) => a.id), [1, 2, 3]);
  });
}
