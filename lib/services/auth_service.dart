import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Handles 4-digit PIN storage/verification and biometric authentication.
class AuthService {
  static const String _pinHashKey = 'vault_pin_hash';
  static const String _biometricsEnabledKey = 'biometrics_enabled';

  final LocalAuthentication _localAuth;

  AuthService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  String _hashPin(String pin) {
    final bytes = utf8.encode('private_vault_salt:$pin');
    return sha256.convert(bytes).toString();
  }

  /// Returns true if the user has already configured a 4-digit PIN.
  Future<bool> hasPinSetup() async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(_pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  /// Saves a new 4-digit numeric PIN (hashed with SHA-256).
  Future<void> setPin(String pin) async {
    if (pin.length != 4 || int.tryParse(pin) == null) {
      throw ArgumentError('PIN must be exactly 4 numeric digits.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinHashKey, _hashPin(pin));
  }

  /// Verifies the entered 4-digit PIN against the stored hash.
  Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(_pinHashKey);
    if (storedHash == null) return false;
    return storedHash == _hashPin(pin);
  }

  Future<bool> isBiometricsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_biometricsEnabledKey) ?? true;
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricsEnabledKey, enabled);
  }

  /// Checks whether the device supports biometric authentication and has
  /// enrolled credentials.
  Future<bool> canUseBiometrics() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!isSupported || !canCheck) return false;
      final available = await _localAuth.getAvailableBiometrics();
      return available.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  /// Triggers the system biometric prompt (fingerprint / face unlock).
  Future<bool> authenticateWithBiometrics() async {
    try {
      final canUse = await canUseBiometrics();
      if (!canUse) return false;
      return await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock PrivateVault',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
