// lib/services/auth_service.dart
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The current state of the app lock.
enum AuthStatus {
  /// Startup state, before [AuthService.init] has resolved whether a
  /// password exists.
  unknown,

  /// No password has been set yet — the user must create one.
  needsSetup,

  /// A password exists and the app is locked awaiting entry.
  locked,

  /// The user has authenticated for this session.
  unlocked,
}

/// Number of PBKDF2 iterations. High enough to slow brute force on a local
/// device while staying responsive.
const int _kIterations = 100000;

/// Length of the derived key (and salt) in bytes.
const int _kKeyLength = 32;
const int _kSaltLength = 16;

/// Derives a key from [password] and [salt] using PBKDF2-HMAC-SHA256.
///
/// Top-level so it can be unit-tested without the secure-storage plugin.
List<int> pbkdf2(
  String password,
  List<int> salt, {
  int iterations = _kIterations,
  int keyLength = _kKeyLength,
}) {
  final hmac = Hmac(sha256, utf8.encode(password));
  const hashLength = 32; // sha256 output length in bytes
  final blockCount = (keyLength / hashLength).ceil();
  final derived = <int>[];

  for (var block = 1; block <= blockCount; block++) {
    // INT_32_BE(block) appended to the salt for the first iteration.
    final blockIndex = Uint8List(4)
      ..[0] = (block >> 24) & 0xff
      ..[1] = (block >> 16) & 0xff
      ..[2] = (block >> 8) & 0xff
      ..[3] = block & 0xff;

    var u = hmac.convert([...salt, ...blockIndex]).bytes;
    final t = List<int>.from(u);

    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    derived.addAll(t);
  }

  return derived.sublist(0, keyLength);
}

/// Constant-time comparison of two byte lists to avoid timing leaks.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var result = 0;
  for (var i = 0; i < a.length; i++) {
    result |= a[i] ^ b[i];
  }
  return result == 0;
}

/// Owns the single-password app lock: hashing, persistence and lock state.
///
/// Credentials are stored in the OS keystore via [FlutterSecureStorage] as two
/// base64 strings (salt + hash). The plaintext password is never persisted.
class AuthService extends ChangeNotifier {
  AuthService({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kHashKey = 'app_lock_hash';
  static const _kSaltKey = 'app_lock_salt';

  AuthStatus _status = AuthStatus.unknown;
  AuthStatus get status => _status;

  /// Resolves the initial state at startup: [AuthStatus.needsSetup] when no
  /// password exists, otherwise [AuthStatus.locked].
  Future<void> init() async {
    final exists = await hasPasswordSet();
    _status = exists ? AuthStatus.locked : AuthStatus.needsSetup;
    notifyListeners();
  }

  Future<bool> hasPasswordSet() async {
    return (await _storage.read(key: _kHashKey)) != null;
  }

  /// Creates (or replaces) the app-lock password and unlocks the session.
  Future<void> setPassword(String password) async {
    final salt = _randomSalt();
    final hash = pbkdf2(password, salt);
    await _storage.write(key: _kSaltKey, value: base64Encode(salt));
    await _storage.write(key: _kHashKey, value: base64Encode(hash));
    _status = AuthStatus.unlocked;
    notifyListeners();
  }

  /// Verifies [password]; on success transitions to [AuthStatus.unlocked].
  Future<bool> verifyPassword(String password) async {
    final ok = await _verifyOnly(password);
    if (ok) {
      _status = AuthStatus.unlocked;
      notifyListeners();
    }
    return ok;
  }

  /// Verifies [oldPassword] then replaces it with [newPassword].
  Future<bool> changePassword(String oldPassword, String newPassword) async {
    if (!await _verifyOnly(oldPassword)) return false;
    await setPassword(newPassword);
    return true;
  }

  /// Verifies [currentPassword] then deletes the stored credentials.
  ///
  /// The current session stays unlocked; the lock only reappears (as setup) on
  /// the next launch via [init].
  Future<bool> removePassword(String currentPassword) async {
    if (!await _verifyOnly(currentPassword)) return false;
    await _storage.delete(key: _kHashKey);
    await _storage.delete(key: _kSaltKey);
    _status = AuthStatus.unlocked;
    notifyListeners();
    return true;
  }

  /// Re-locks the app without removing the stored password.
  void lock() {
    _status = AuthStatus.locked;
    notifyListeners();
  }

  /// Compares [password] against the stored hash without mutating state.
  Future<bool> _verifyOnly(String password) async {
    final saltB64 = await _storage.read(key: _kSaltKey);
    final hashB64 = await _storage.read(key: _kHashKey);
    if (saltB64 == null || hashB64 == null) return false;
    final derived = pbkdf2(password, base64Decode(saltB64));
    return constantTimeEquals(derived, base64Decode(hashB64));
  }

  List<int> _randomSalt() {
    final rng = Random.secure();
    return List<int>.generate(_kSaltLength, (_) => rng.nextInt(256));
  }
}
