import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/core/api/netease_client.dart';
import 'package:kumone_flutter/ui/pages/login_page.dart';
import 'package:kumone_flutter/ui/widgets/glass_category_chip.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('login exposes QR only and disposes its polling timer', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
    final client = NeteaseClient.instance;
    await client.ensureReady();
    final paths = <String>[];
    final interceptor = InterceptorsWrapper(onRequest: (options, handler) {
      paths.add(options.uri.path);
      handler.resolve(Response(requestOptions: options,
        data: options.uri.path.contains('unikey')
          ? {'code': 200, 'unikey': 'synthetic-qr-key'}
          : {'code': 801}));
    });
    client.dio.interceptors.add(interceptor);
    addTearDown(() => client.dio.interceptors.remove(interceptor));
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    await tester.pumpAndSettle();
    expect(find.byType(QrLoginPanel), findsOneWidget);
    expect(find.byType(GlassCategoryChip), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('打开网易云音乐 App 扫一扫'), findsOneWidget);
    expect(paths.any((path) => path.contains('unikey')), isTrue);
    expect(paths.any((path) => path.contains('cellphone') || path.contains('captcha')), isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
