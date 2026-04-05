import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';
import 'api_service.dart';

/// Service untuk autentikasi (login/logout) dan manajemen user session.
class AuthService {
  final ApiService _api = ApiService();

  /// Login ke API, simpan token + user data.
  /// Returns [UserModel] jika berhasil, throws [Exception] jika gagal.
  Future<UserModel> login(String email, String password) async {
    final response = await _api.post('/login', body: {
      'email': email,
      'password': password,
      'device_name': 'flutter-app',
    });

    if (!response.success) {
      throw Exception(response.message);
    }

    // Simpan token
    final token = response.data['token'];
    await _api.saveToken(token);

    // Parse dan simpan user
    final user = UserModel.fromJson(response.data['user']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.userKey, jsonEncode(response.data['user']));

    return user;
  }

  /// Logout — revoke token di server dan hapus local.
  Future<void> logout() async {
    await _api.post('/logout');
    await _api.clearToken();
  }

  /// Cek apakah sudah ada saved session (auto-login).
  Future<UserModel?> getSavedUser() async {
    await _api.loadToken();
    if (!_api.isAuthenticated) return null;

    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(AppConstants.userKey);
    if (userJson == null) return null;

    try {
      return UserModel.fromJson(jsonDecode(userJson));
    } catch (_) {
      return null;
    }
  }

  /// Refresh user data dari server.
  Future<UserModel?> refreshUser() async {
    final response = await _api.get('/user');
    if (!response.success) return null;

    final user = UserModel.fromJson(response.data);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.userKey, jsonEncode(response.data));
    return user;
  }
}
