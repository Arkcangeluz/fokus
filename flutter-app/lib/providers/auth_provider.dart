import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  User? _user;
  bool _loading = true;
  String? _error;

  User? get user => _user;
  bool get loading => _loading;
  bool get isAuthenticated => _api.hasToken;
  String? get error => _error;

  Future<void> init() async {
    await _api.loadTokens();
    if (_api.hasToken) {
      try {
        final data = await _api.get('/api/v1/auth/me');
        _user = User.fromJson(data);
      } catch (_) {
        await _api.clearTokens();
      }
    }
    _loading = false;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.post('/api/v1/auth/login', body: {'email': email, 'password': password});
      await _api.setTokens(data['access_token'], data['refresh_token']);
      final userData = await _api.get('/api/v1/auth/me');
      _user = User.fromJson(userData);
      _loading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(String email, String password, String fullName) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await _api.post('/api/v1/auth/register', body: {'email': email, 'password': password, 'full_name': fullName});
      return await login(email, password);
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  void logout() {
    _api.clearTokens();
    _user = null;
    notifyListeners();
  }
}
