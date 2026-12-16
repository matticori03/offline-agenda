import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Abstraction over device biometric / PIN authentication for testability.
abstract class BiometricAuthService {
  Future<bool> isSupported();
  Future<bool> authenticate({required String localizedReason});
}

/// Real `local_auth` implementation supporting fingerprint, face & device PIN.
class LocalAuthBiometricService implements BiometricAuthService {
  LocalAuthBiometricService() : _auth = LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isSupported() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported || canCheck;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

/// Deterministic test double for widget & unit tests.
class FakeBiometricAuthService implements BiometricAuthService {
  FakeBiometricAuthService({
    this.supported = true,
    this.shouldAuthenticate = true,
  });

  final bool supported;
  bool shouldAuthenticate;
  int authenticateCalls = 0;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    authenticateCalls++;
    return shouldAuthenticate;
  }
}

final biometricAuthServiceProvider = Provider<BiometricAuthService>((ref) {
  return LocalAuthBiometricService();
});
