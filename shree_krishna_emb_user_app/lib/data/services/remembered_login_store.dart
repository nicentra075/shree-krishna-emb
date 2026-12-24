import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shree_krishna_emb/core/constants/app_constants.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';

typedef RememberedLogin = ({String email, String password});

/// Stores the "Remember me" login on this device. The email lives in
/// SharedPreferences; the password only ever in encrypted storage (Android
/// Keystore / iOS Keychain), limited to this device.
///
/// Secure storage can fail (e.g. a reset Keystore). That must never block
/// signing in, so failures just mean there is no password to prefill.
class RememberedLoginStore {
  RememberedLoginStore({
    required SharedPreferences prefs,
    FlutterSecureStorage secureStorage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.unlocked_this_device,
      ),
    ),
  }) : _prefs = prefs,
       _secure = secureStorage;

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  bool get _isRemembered =>
      _prefs.getBool(AppConstants.prefKeyRememberMe) ?? false;

  /// Call once at startup. Deletes the plain-text password older versions
  /// saved, and any secure password left from a previous install: the iOS
  /// Keychain survives uninstalling the app, SharedPreferences do not.
  Future<void> cleanUp() async {
    await _prefs.remove(AppConstants.prefKeySavedPassword);
    if (!_isRemembered) await _deletePassword();
  }

  Future<RememberedLogin?> read() async {
    if (!_isRemembered) return null;
    String? password;
    try {
      password = await _secure.read(key: AppConstants.secureKeySavedPassword);
    } catch (e) {
      AppLogger.logError('Could not read the remembered login', error: e);
    }
    return (
      email: _prefs.getString(AppConstants.prefKeySavedEmail) ?? '',
      password: password ?? '',
    );
  }

  Future<void> save({required String email, required String password}) async {
    await _prefs.setBool(AppConstants.prefKeyRememberMe, true);
    await _prefs.setString(AppConstants.prefKeySavedEmail, email);
    try {
      await _secure.write(
        key: AppConstants.secureKeySavedPassword,
        value: password,
      );
    } catch (e) {
      AppLogger.logError('Could not save the remembered login', error: e);
    }
  }

  Future<void> clear() async {
    await _prefs.remove(AppConstants.prefKeyRememberMe);
    await _prefs.remove(AppConstants.prefKeySavedEmail);
    await _deletePassword();
  }

  Future<void> _deletePassword() async {
    try {
      await _secure.delete(key: AppConstants.secureKeySavedPassword);
    } catch (e) {
      AppLogger.logError('Could not delete the remembered login', error: e);
    }
  }
}
