import 'package:encrypt/encrypt.dart';
import 'package:pointycastle/asymmetric/api.dart' show RSAPublicKey, RSAPrivateKey;
import 'package:itv/config/config.dart';
import 'package:pointycastle/asymmetric/api.dart';
class Rsa {
  /// 可选：全局配置的公钥 PEM。如果在调用 [setEncrypt] 时未传入 publicKeyPem，
  /// 则会使用此处配置的值。
  static String? defaultPublicKeyPem;

  /// 使用 RSA OAEP SHA256 加密字符串
  ///
  /// - [secrectKey] 要加密的明文
  /// - [publicKeyPem] 可选的公钥 PEM 字符串；若为空则使用 [defaultPublicKeyPem]
  /// 返回 base64 编码的密文
  static Future<String> setEncrypt(String secrectKey, [String? publicKeyPem]) {
    try {
      final pem =CONFIG['pwdKey'];
      if (pem == null || pem.trim().isEmpty) {
        throw ArgumentError('未提供 RSA 公钥：请传入 publicKeyPem 或设置 Rsa.defaultPublicKeyPem');
      }

      final parser = RSAKeyParser();
      final publicKey = parser.parse(pem) as RSAPublicKey;

      final rsa = RSA(
        publicKey: publicKey,
        encoding: RSAEncoding.OAEP,
        digest: RSADigest.SHA256,
      );

      final encrypter = Encrypter(rsa);
      final encrypted = encrypter.encrypt(secrectKey);
      return Future.value(encrypted.base64);
    } catch (e) {
      throw Exception('RSA加密失败: $e');
    }
  }

  /// 使用 RSA OAEP SHA256 解密 base64 密文
  ///
  /// - [encryptedBase64] base64 编码的密文
  /// - [privateKeyPem] 私钥 PEM 字符串
  /// 返回解密后的明文
  static String decryptWithPrivateKey(
      String encryptedBase64,
      String privateKeyPem,
      ) {
    try {
      final cleanBase64 = encryptedBase64.trim().replaceAll(RegExp(r'\s+'), '');

      final parser = RSAKeyParser();
      final privateKey = parser.parse(privateKeyPem) as RSAPrivateKey;

      final rsa = RSA(
        privateKey: privateKey,
        encoding: RSAEncoding.OAEP,
        digest: RSADigest.SHA256,
      );

      final encrypter = Encrypter(rsa);
      final decrypted = encrypter.decrypt64(cleanBase64);
      return decrypted;
    } catch (e) {
      throw Exception('RSA解密失败: $e');
    }
  }
}
