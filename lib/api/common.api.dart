import '../http/http.dart';
import 'package:itv/utils/rsa.dart';

class CommonApi {
  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
  }) async {
    final response = await http.post(
      '/api-saas-auth/core/public/pwd/login2r',
      data: {
        'name': name,
        'email': email,
      },
    );
    return response.data;
  }


  static Future<Map<String, dynamic>> loginUser({
    required String account,
    required String secrectKey,
  }) async {
    final key = await Rsa.setEncrypt(secrectKey);
    final response = await http.post(
      '/api-auth/public/encSsoLogin',
      data: {
        'account': account,
        'secrectKey': key,
      },
    );
    return response.data;
  }

  static Future<Map<String, dynamic>> getUserMessage({
    required String userCode
  }) async {
    final response = await http.get(
      '/api-lmes/user/login',
      queryParameters: {
        'loginName': userCode,
        'timezoneOffset': 0,
      },
    );
    return response.data;
  }

  static Future<Map<String, dynamic>> getMessage({
    required String industryParkCode
  }) async {
    final response = await http.post(
      '/api-lmes/msgTaskAllocation/msgCenter',
      data: {
        'industryParkCode': industryParkCode
      },
    );
    return response.data;
  }
}


