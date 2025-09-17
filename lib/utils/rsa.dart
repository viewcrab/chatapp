import 'package:encrypt/encrypt.dart';
import 'package:itv/config/config.dart';
import 'package:pointycastle/asymmetric/api.dart';
class Rsa {
  /// 检查并请求存储权限（适配 Android 13+ 和旧版本）
  static Future<String> setEncrypt(String data) async  {
    try {
      // 处理公钥字符串，移除所有换行符

      // 从字符串加载公钥
      final publicKey = RSAKeyParser().parse(CONFIG['pwdKey']) as RSAPublicKey;

      // 创建加密器
      final encrypter = Encrypter(RSA(publicKey: publicKey));

      // 加密并返回Base64编码结果
      final encrypted = encrypter.encrypt(data);
      return encrypted.base64;
    } catch (e) {
      throw Exception('RSA加密失败: $e');
    }
  }
}