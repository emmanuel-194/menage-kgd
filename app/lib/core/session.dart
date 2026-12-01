import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'api.dart';

/// Utilisateur connecté et jeton d'authentification.
class Session extends ChangeNotifier {
  Session(this.api, this._prefs) {
    api.onUnauthorized = () {
      if (user != null) logout();
    };
  }

  final ApiClient api;
  final SharedPreferences _prefs;
  static const _tokenKey = 'kgd_token';

  AppUser? user;
  bool loading = true;

  Future<void> restore() async {
    final saved = _prefs.getString(_tokenKey);
    if (saved != null) {
      api.token = saved;
      try {
        final r = await api.get('/auth/me');
        user = AppUser.fromJson(r['utilisateur'] as Map<String, dynamic>);
      } catch (_) {
        api.token = null;
        await _prefs.remove(_tokenKey);
      }
    }
    loading = false;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final r = await api.post('/auth/login', {'email': email.trim(), 'motDePasse': password});
    await _accept(r as Map<String, dynamic>);
  }

  Future<void> register(Map<String, dynamic> data) async {
    final r = await api.post('/auth/inscription', data);
    await _accept(r as Map<String, dynamic>);
  }

  Future<void> _accept(Map<String, dynamic> r) async {
    api.token = r['token'] as String;
    await _prefs.setString(_tokenKey, api.token!);
    user = AppUser.fromJson(r['utilisateur'] as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    user = null;
    await _prefs.remove(_tokenKey);
    notifyListeners();
  }
}
