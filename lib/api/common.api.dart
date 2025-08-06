import '../http/http.dart';

// import 'dart:convert'
Future<Map<String, dynamic>> createUser({
  required String name,
  required String email,
}) async {
  print('----========================================');
  final response = await http.post(
    '/api-saas-auth/core/public/pwd/login2r',
    data: {
      'name': name,
      'email': email,
    },
  );
  print('----========================================');
  print(response.data);
  return response.data;
}
