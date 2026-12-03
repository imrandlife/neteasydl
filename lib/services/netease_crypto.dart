import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

class NeteaseCrypto {
  static const String _presetKey = '0CoJUm6Qyw8W8jud';
  static const String _iv = '0102030405060708';
  static const String _publicKey =
      '00e0b509f6259df8642dbc35662901477df22677ec152b5ff68ace615bb7b725152b3ab17a876aea8a5aa76d2e417629ec4ee341f56135fccf695280104e0312ecbda92557c93870114af6c9d05c4f7f0c3685b7a46bee255932575cce10b424d81ec294a1410e50f62325af4588e38394dc4d40d5d386373ac5534e4390095ca2';
  static const String _exponent = '010001';
  static const String _eapiKey = 'e82ckenh8dichen8';

  static String _randomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random();
    return List.generate(length, (index) => chars[rand.nextInt(chars.length)]).join();
  }

  static String _aesEncrypt(String text, String keyStr) {
    final key = enc.Key.fromUtf8(keyStr);
    final iv = enc.IV.fromUtf8(_iv);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc, padding: 'PKCS7'));
    final encrypted = encrypter.encrypt(text, iv: iv);
    return encrypted.base64;
  }

  static String _rsaEncrypt(String text) {
    final reversedText = text.split('').reversed.join();
    final bytes = utf8.encode(reversedText);
    BigInt base = BigInt.zero;
    for (var b in bytes) {
      base = (base << 8) | BigInt.from(b);
    }
    final exp = BigInt.parse(_exponent, radix: 16);
    final mod = BigInt.parse(_publicKey, radix: 16);
    final result = base.modPow(exp, mod);
    return result.toRadixString(16).padLeft(256, '0');
  }

  static Map<String, String> weapi(Map<String, dynamic> data) {
    final text = jsonEncode(data);
    final secretKey = _randomString(16);
    final params1 = _aesEncrypt(text, _presetKey);
    final params = _aesEncrypt(params1, secretKey);
    final encSecKey = _rsaEncrypt(secretKey);
    return {
      'params': params,
      'encSecKey': encSecKey,
    };
  }

  /// EAPI encryption used by Netease client for audio stream URLs
  static Map<String, String> eapi(String url, Map<String, dynamic> data) {
    final text = jsonEncode(data);
    final message = 'nobody${url}use${text}md5forencrypt';
    final digest = md5.convert(utf8.encode(message)).toString();
    final plain = '$url-36cd479b6b5-$text-36cd479b6b5-$digest';

    final key = enc.Key.fromUtf8(_eapiKey);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.ecb, padding: 'PKCS7'));
    final encrypted = encrypter.encrypt(plain);
    final hexString = encrypted.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();

    return {'params': hexString};
  }
}
