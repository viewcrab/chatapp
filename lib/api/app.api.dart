import '../http/http.dart';
import 'package:itv/utils/rsa.dart';

class AppApi {
  static Future<Map<String, dynamic>> getAppList({
    required String account,
    required String orgId,
  }) async {
    final response = await http.post(
      '/api-lmes/public/sys/AndroidApp/DownloadListapp',
      data: {
        'account': account,
        'orgId': orgId,
      },
    );
    return response.data;
  }

  static Future<Map<String, dynamic>> getApp({
    required int ID
  }) async {
    final response = await http.get(
      '/api-lmes/public/sys/AndroidApp/DownloadAPKByID',
      queryParameters: {
        'ID': ID,
      },
    );
    return response.data;
  }
}


