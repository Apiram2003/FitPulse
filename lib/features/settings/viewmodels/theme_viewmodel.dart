import 'package:flutter/material.dart';

import '../repositories/theme_preferences_repository.dart';

class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel(this._repository);
  final ThemePreferencesRepository _repository;
  ThemeMode _mode = ThemeMode.light;
  ThemeMode get mode => _mode;
  Future<bool> _pending = Future.value(true);
  int _revision = 0;

  Future<void> load() async {
    final saved = await _repository.load();
    if (_revision == 0 && saved != _mode) {
      _mode = saved;
      notifyListeners();
    }
  }

  Future<bool> select(ThemeMode next) {
    if (next == ThemeMode.system) return Future.value(false);
    if (next == _mode) return _pending;
    _mode = next;
    _revision++;
    // Serialize writes so a slower earlier request cannot win.
    _pending = _pending.then((_) => _repository.save(next));
    notifyListeners();
    return _pending;
  }
}
