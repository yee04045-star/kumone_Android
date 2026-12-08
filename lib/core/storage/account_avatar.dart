import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AccountAvatar {
  static Future<File> _file(int uid) async => File(p.join(
      (await getApplicationSupportDirectory()).path, 'account_avatar_$uid.image'));

  static Future<String?> saved(int uid) async {
    try {
      final file = await _file(uid);
      return await file.exists() && await file.length() > 0 ? file.uri.toString() : null;
    } catch (_) { return null; }
  }

  static Future<String?> cache(int uid, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !['https', 'http'].contains(uri.scheme)) return null;
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 8)));
    File? partial;
    try {
      final target = await _file(uid);
      await target.parent.create(recursive: true);
      partial = File('${target.path}.part');
      final response = await dio.get<List<int>>(url,
        options: Options(responseType: ResponseType.bytes));
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty || bytes.length > 8 * 1024 * 1024 ||
          !(response.headers.value('content-type') ?? '').startsWith('image/')) {
        return null;
      }
      await partial.writeAsBytes(bytes, flush: true);
      if (await target.exists()) await target.delete();
      await partial.rename(target.path);
      return target.uri.toString();
    } catch (_) { return null; }
    finally {
      dio.close(force: true);
      if (partial != null && await partial.exists()) await partial.delete();
    }
  }
}
