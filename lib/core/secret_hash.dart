import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Salted PBKDF2-HMAC-SHA256 hash for the local login password and app-lock
/// PIN. The stored value never contains the secret itself.
///
/// Format: `pbkdf2$iterations$saltBase64$hashBase64`.
class SecretHash {
  SecretHash._();

  /// Cost factor. High enough to slow brute force, still fast on a phone.
  static const int iterations = 20000;
  static const int _saltLength = 16;
  static const int _keyLength = 32;

  static Future<String> create(String secret) async {
    final random = Random.secure();
    final salt = List<int>.generate(_saltLength, (_) => random.nextInt(256));
    final hash = _derive(secret, salt, iterations);
    return 'pbkdf2\$$iterations\$${base64.encode(salt)}\$${base64.encode(hash)}';
  }

  /// Checks [secret] against a stored [SecretHash] value.
  static bool verify(String secret, String stored) {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != 'pbkdf2') return false;
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds < 1 || rounds > 1000000) return false;
    final List<int> salt;
    final List<int> expected;
    try {
      salt = base64.decode(parts[2]);
      expected = base64.decode(parts[3]);
    } catch (_) {
      return false;
    }
    final actual = _derive(secret, salt, rounds);
    return constantTimeEquals(actual, expected);
  }

  /// Compares two byte lists without short-circuiting on the first difference.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static bool constantTimeStringEquals(String a, String b) =>
      constantTimeEquals(utf8.encode(a), utf8.encode(b));

  static List<int> _derive(String secret, List<int> salt, int rounds) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    final block = BytesBuilder(copy: false)
      ..add(salt)
      ..add(const [0, 0, 0, 1]);
    var u = hmac.convert(block.toBytes()).bytes;
    final result = Uint8List.fromList(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result.length == _keyLength
        ? result
        : result.sublist(0, _keyLength);
  }
}
