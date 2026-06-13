// lib/services/auth_service.dart
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Manages the local app-lock state.
///
/// Credentials are NEVER stored in the (plaintext) SQLite database. The PIN,
/// recovery answer, and backup code are kept only as salted SHA-256 hashes in
/// the OS keystore via [FlutterSecureStorage]. This object is provided app-wide
/// as a [ChangeNotifier] so the [AuthGate] can react to lock/unlock changes.
class AuthService extends ChangeNotifier {
  static const _kLockEnabled = 'lock_enabled';
  static const _kPinSalt = 'pin_salt';
  static const _kPinHash = 'pin_hash';
  static const _kRecoveryQuestion = 'recovery_question';
  static const _kAnswerSalt = 'answer_salt';
  static const _kAnswerHash = 'answer_hash';
  static const _kBackupCodeSalt = 'backup_code_salt';
  static const _kBackupCodeHash = 'backup_code_hash';

  /// Number of consecutive failed PIN attempts before a lockout delay applies.
  static const _maxAttemptsBeforeDelay = 3;

  final FlutterSecureStorage _storage;

  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  bool _isInitialized = false;
  bool _isPinConfigured = false;
  bool _isLocked = true;
  int _failedAttempts = 0;

  /// True once the initial secure-storage read has completed.
  bool get isInitialized => _isInitialized;

  /// True when an app-lock PIN has been set up and enabled.
  bool get isPinConfigured => _isPinConfigured;

  /// True when the app should be hidden behind the lock screen.
  bool get isLocked => _isLocked;

  /// Number of failed attempts since the last successful unlock.
  int get failedAttempts => _failedAttempts;

  /// Loads the configured state from secure storage. Safe to call once at
  /// startup. If the platform has no keystore backend available, the app
  /// degrades gracefully to "not configured" rather than crashing.
  Future<void> init() async {
    try {
      final enabled = await _storage.read(key: _kLockEnabled);
      final hash = await _storage.read(key: _kPinHash);
      _isPinConfigured = enabled == 'true' && hash != null;
    } catch (_) {
      _isPinConfigured = false;
    }
    _isLocked = _isPinConfigured;
    _isInitialized = true;
    notifyListeners();
  }

  /// First-run setup. Persists salted hashes for the PIN and recovery answer,
  /// generates and returns a one-time backup code (shown to the user once),
  /// and leaves the app unlocked.
  Future<String> setup({
    required String pin,
    required String question,
    required String answer,
  }) async {
    final backupCode = _generateBackupCode();

    final pinSalt = _newSalt();
    final answerSalt = _newSalt();
    final codeSalt = _newSalt();

    await _storage.write(key: _kPinSalt, value: pinSalt);
    await _storage.write(key: _kPinHash, value: _hash(pinSalt, pin));
    await _storage.write(key: _kRecoveryQuestion, value: question);
    await _storage.write(key: _kAnswerSalt, value: answerSalt);
    await _storage.write(
        key: _kAnswerHash, value: _hash(answerSalt, _normalize(answer)));
    await _storage.write(key: _kBackupCodeSalt, value: codeSalt);
    await _storage.write(
        key: _kBackupCodeHash, value: _hash(codeSalt, _normalize(backupCode)));
    await _storage.write(key: _kLockEnabled, value: 'true');

    _isPinConfigured = true;
    _isLocked = false;
    _failedAttempts = 0;
    notifyListeners();
    return backupCode;
  }

  /// Verifies the PIN and unlocks on success. On failure, increments the
  /// attempt counter; callers can use [lockoutDelay] to throttle retries.
  Future<bool> verifyPin(String pin) async {
    final ok = await _matches(_kPinSalt, _kPinHash, pin);
    if (ok) {
      _failedAttempts = 0;
      _isLocked = false;
    } else {
      _failedAttempts++;
    }
    notifyListeners();
    return ok;
  }

  /// Lock the app (in-memory only — no storage write).
  void lock() {
    if (!_isPinConfigured || _isLocked) return;
    _isLocked = true;
    notifyListeners();
  }

  /// The recovery question to display on the recovery screen.
  Future<String?> getRecoveryQuestion() => _readQuiet(_kRecoveryQuestion);

  /// Verifies a recovery factor (security answer or backup code) and, on
  /// success, rewrites the PIN hash only — all app data and recovery settings
  /// are preserved — then unlocks.
  Future<bool> verifyRecoveryAndReset({
    String? answer,
    String? backupCode,
    required String newPin,
  }) async {
    bool ok = false;
    if (answer != null) {
      ok = await _matches(_kAnswerSalt, _kAnswerHash, _normalize(answer));
    } else if (backupCode != null) {
      ok = await _matches(
          _kBackupCodeSalt, _kBackupCodeHash, _normalize(backupCode));
    }
    if (!ok) return false;

    await _writePin(newPin);
    _failedAttempts = 0;
    _isLocked = false;
    notifyListeners();
    return true;
  }

  /// Changes the PIN after verifying the current one.
  Future<bool> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!await _matches(_kPinSalt, _kPinHash, currentPin)) return false;
    await _writePin(newPin);
    notifyListeners();
    return true;
  }

  /// Updates the recovery question and answer.
  Future<void> updateRecovery({
    required String question,
    required String answer,
  }) async {
    final salt = _newSalt();
    await _storage.write(key: _kRecoveryQuestion, value: question);
    await _storage.write(key: _kAnswerSalt, value: salt);
    await _storage.write(
        key: _kAnswerHash, value: _hash(salt, _normalize(answer)));
  }

  /// Disables the lock after verifying the current PIN, clearing all lock keys.
  Future<bool> disableLock(String currentPin) async {
    if (!await _matches(_kPinSalt, _kPinHash, currentPin)) return false;
    for (final key in const [
      _kLockEnabled,
      _kPinSalt,
      _kPinHash,
      _kRecoveryQuestion,
      _kAnswerSalt,
      _kAnswerHash,
      _kBackupCodeSalt,
      _kBackupCodeHash,
    ]) {
      await _storage.delete(key: key);
    }
    _isPinConfigured = false;
    _isLocked = false;
    _failedAttempts = 0;
    notifyListeners();
    return true;
  }

  /// Suggested delay before the next attempt is allowed, scaling with the
  /// number of failures past the threshold.
  Duration get lockoutDelay {
    if (_failedAttempts < _maxAttemptsBeforeDelay) return Duration.zero;
    final over = _failedAttempts - _maxAttemptsBeforeDelay + 1;
    return Duration(seconds: (over * 5).clamp(5, 60));
  }

  // --- internals ---

  Future<void> _writePin(String pin) async {
    final salt = _newSalt();
    await _storage.write(key: _kPinSalt, value: salt);
    await _storage.write(key: _kPinHash, value: _hash(salt, pin));
  }

  Future<bool> _matches(String saltKey, String hashKey, String value) async {
    final salt = await _readQuiet(saltKey);
    final expected = await _readQuiet(hashKey);
    if (salt == null || expected == null) return false;
    return _hash(salt, value) == expected;
  }

  Future<String?> _readQuiet(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  String _normalize(String value) => value.trim().toLowerCase();

  String _hash(String salt, String value) {
    final bytes = utf8.encode('$salt$value');
    return base64Encode(sha256.convert(bytes).bytes);
  }

  String _newSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  String _generateBackupCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no ambiguous chars
    final rng = Random.secure();
    final chars = List<String>.generate(
        12, (_) => alphabet[rng.nextInt(alphabet.length)]);
    final buf = StringBuffer();
    for (var i = 0; i < chars.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(chars[i]);
    }
    return buf.toString(); // e.g. ABCD-EFGH-JKLM
  }
}
