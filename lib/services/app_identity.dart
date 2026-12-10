import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

const _installationIdKey = 'gtracker.installation_id';

// Restrict generated identifiers to characters accepted by the tracker protocol.
const _alphabet =
    '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

// Share an in-flight load so concurrent callers use the same stored identifier.
Future<String>? _installationId;

/// Loads the installation ID at startup, creating and saving it on first launch.
Future<String> loadInstallationId() async {
  final pending = _installationId ??= _readOrCreateInstallationId();
  try {
    return await pending;
  } catch (_) {
    // Let a later call retry if storage access or ID creation failed.
    if (identical(_installationId, pending)) _installationId = null;
    rethrow;
  }
}

/// Reads the saved identifier or securely generates and persists a new one.
Future<String> _readOrCreateInstallationId() async {
  final preferences = SharedPreferencesAsync();
  final savedId = await preferences.getString(_installationIdKey);
  // Replace missing or malformed values with a fresh identifier.
  if (savedId != null && RegExp(r'^[A-Za-z0-9]{22}$').hasMatch(savedId)) {
    return savedId;
  }

  final random = Random.secure();
  final id = List.generate(
    22,
    (_) => _alphabet[random.nextInt(_alphabet.length)],
  ).join();

  await preferences.setString(_installationIdKey, id);
  return id;
}
