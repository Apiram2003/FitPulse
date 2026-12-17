import 'package:flutter/foundation.dart';

enum AuthFeedback { idle, loading, unavailable, error, verified }

/// Route-local feedback only. Never holds credentials or access state.
class AuthFormViewModel extends ChangeNotifier {
  AuthFeedback _feedback = AuthFeedback.idle;
  AuthFeedback get feedback => _feedback;

  void present(AuthFeedback next) {
    if (next == _feedback) return;
    _feedback = next;
    notifyListeners();
  }
}
