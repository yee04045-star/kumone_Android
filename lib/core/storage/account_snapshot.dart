import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class AccountSnapshot {
  static const _key = 'kumone.accountSnapshot.v1';
  static String _sessionKey(String session) => sha256.convert(utf8.encode(session)).toString();

  static Future<Map<String, dynamic>?> read(String session) async {
    if (session.isEmpty) return null;
    try {
      final raw = await SharedPreferencesAsync().getString(_key);
      if (raw == null) return null;
      final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return data['session'] == _sessionKey(session) ? data : null;
    } catch (_) { return null; }
  }

  static Future<void> clear() => SharedPreferencesAsync().remove(_key);

  static Future<void> write(String session, UserProfile profile,
      List<PlaylistSummary> playlists, Set<int> likedIds,
      List<AlbumSummary> albums, List<ArtistSummary> artists) async {
    if (session.isEmpty) return;
    await SharedPreferencesAsync().setString(_key, jsonEncode({
      'session': _sessionKey(session),
      'profile': {
        'userId': profile.userId, 'nickname': profile.nickname,
        'avatarUrl': profile.avatarUrl, 'backgroundUrl': profile.backgroundUrl,
        'signature': profile.signature, 'vipType': profile.vipType,
      },
      'playlists': [for (final p in playlists) {
        'id': p.id, 'name': p.name, 'coverImgUrl': p.coverUrl,
        'playCount': p.playCount, 'trackCount': p.trackCount,
        'copywriter': p.copywriter, 'specialType': p.specialType,
        'privacy': p.privacy, 'subscribed': p.subscribed, 'trackIds': p.trackIds,
        if (p.creator != null) 'creator': {
          'userId': p.creator!.userId, 'nickname': p.creator!.nickname,
        },
      }],
      'likedIds': likedIds.toList(),
      'albums': [for (final a in albums) {
        'id': a.id, 'name': a.name, 'picUrl': a.picUrl,
        'artist': {'id': a.artistId, 'name': a.artistName},
        'publishTime': a.publishTime, 'size': a.size, 'subType': a.subType, 'alias': a.alias,
      }],
      'artists': [for (final a in artists) {
        'id': a.id, 'name': a.name, 'picUrl': a.picUrl,
        'albumSize': a.albumSize, 'musicSize': a.musicSize,
        'briefDesc': a.briefDesc, 'alias': a.alias, 'followed': a.followed,
      }],
    }));
  }
}
