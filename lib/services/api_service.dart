import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

/// Service utama untuk semua HTTP request ke API ImamKu.
/// Mengelola token, headers, dan error handling secara terpusat.
class ApiService {
  // Singleton pattern
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _token;

  // ── Token Management ──────────────────────────────────────────

  /// Load token dari SharedPreferences saat app start.
  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(AppConstants.tokenKey);
  }

  /// Simpan token ke memoriy & SharedPreferences.
  Future<void> saveToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.tokenKey, token);
  }

  /// Hapus token (logout).
  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);
  }

  bool get isAuthenticated => _token != null;

  // ── Headers ───────────────────────────────────────────────────

  Map<String, String> get _headers {
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Map<String, String> get _headersNoContentType {
    final headers = {
      'Accept': 'application/json',
    };
    if (_token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  // ── HTTP Methods ──────────────────────────────────────────────

  /// GET request.
  Future<ApiResponse> get(String endpoint) async {
    try {
      final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
      final response = await http.get(uri, headers: _headers);
      return _processResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Koneksi gagal: ${e.toString()}',
        statusCode: 0,
      );
    }
  }

  /// POST request (JSON body).
  Future<ApiResponse> post(String endpoint, {Map<String, dynamic>? body}) async {
    try {
      final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
      final response = await http.post(
        uri,
        headers: _headers,
        body: body != null ? jsonEncode(body) : null,
      );
      return _processResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Koneksi gagal: ${e.toString()}',
        statusCode: 0,
      );
    }
  }

  /// POST request (Multipart / upload file).
  Future<ApiResponse> postMultipart(
    String endpoint, {
    required Map<String, String> fields,
    String? filePath,
    String? fileFieldName,
  }) async {
    try {
      final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_headersNoContentType);
      request.fields.addAll(fields);

      if (filePath != null && fileFieldName != null) {
        request.files.add(await http.MultipartFile.fromPath(fileFieldName, filePath));
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _processResponse(response);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Upload gagal: ${e.toString()}',
        statusCode: 0,
      );
    }
  }

  // ── Response Handler ──────────────────────────────────────────

  ApiResponse _processResponse(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      return ApiResponse(
        success: body['success'] ?? false,
        data: body['data'],
        message: body['message'] ?? '',
        errors: body['errors'],
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Server error (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
  }
}

/// Model response standar dari API.
class ApiResponse {
  final bool success;
  final dynamic data;
  final String message;
  final dynamic errors;
  final int statusCode;

  ApiResponse({
    required this.success,
    this.data,
    required this.message,
    this.errors,
    required this.statusCode,
  });
}
