import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:kumone_flutter/core/api/netease_client.dart';
import 'package:kumone_flutter/core/storage/account_store.dart';
import 'package:kumone_flutter/core/storage/account_snapshot.dart';
import 'package:kumone_flutter/core/models/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline startup preserves verified profile and library, not another session', () async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
    final client = NeteaseClient.instance;
    await client.setCookies({'MUSIC_U': 'test-session'});
    await AccountSnapshot.write('test-session',
      const UserProfile(userId: 1, nickname: 'Offline user'),
      [const PlaylistSummary(id: 2, name: 'My playlist', creator: PlaylistCreator(userId: 1, nickname: 'Offline user'))],
      {3}, [], []);
    expect(await AccountSnapshot.read('other-session'), isNull);
    final interceptor = InterceptorsWrapper(onRequest: (request, handler) {
      handler.reject(DioException(requestOptions: request, type: DioExceptionType.connectionError));
    });
    client.dio.interceptors.add(interceptor);
    addTearDown(() => client.dio.interceptors.remove(interceptor));
    final account = AccountStore();
    addTearDown(account.dispose);
    expect(await account.bootstrap(), isTrue);
    expect(account.profile!.nickname, 'Offline user');
    expect(account.createdPlaylists.single.id, 2);
    expect(account.liked(3), isTrue);
    await AccountSnapshot.clear();
    expect(await AccountSnapshot.read('test-session'), isNull);
  });
}
