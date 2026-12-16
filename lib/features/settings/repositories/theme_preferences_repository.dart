import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemePreferencesRepository {
  ThemePreferencesRepository([this._storage]);
  final SharedPreferencesAsync? _storage;
  static const key = 'fitpulse.theme_mode';

  Future<ThemeMode> load() async {
    try {
      final value = await (_storage ?? SharedPreferencesAsync()).getString(key);
      if (value == 'dark') return ThemeMode.dark;
    } on Exception {
      return ThemeMode.light;
    } on StateError {
      return ThemeMode.light;
    } on TypeError {
      // A different preference type may have been stored under this key.
      return ThemeMode.light;
    }
    return ThemeMode.light;
  }

  Future<bool> save(ThemeMode mode) async {
    if (mode == ThemeMode.system) return false;
    try {
      await (_storage ?? SharedPreferencesAsync()).setString(key, mode.name);
      return true;
    } on Exception {
      return false;
    } on StateError {
      return false;
    }
  }
}
