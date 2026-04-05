/// Konfigurasi konstan untuk aplikasi ImamKu.
class AppConstants {
  // ── Base URL API ──────────────────────────────────────────────
  // Ganti dengan URL ngrok/production Anda.
  // Untuk emulator Android: 'http://10.0.2.2:8000/api'
  // Untuk device fisik / ngrok: 'https://xxxx.ngrok-free.app/api'
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  // ── Shared Preferences Keys ───────────────────────────────────
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';

  // ── App Info ──────────────────────────────────────────────────
  static const String appName = 'ImamKu';
  static const String appVersion = '1.0.0';
}
