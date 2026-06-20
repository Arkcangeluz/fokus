import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class ApiService {
  static final ApiService _instance = ApiService._();
  factory ApiService() => _instance;
  ApiService._();

  String? _accessToken;
  String? _refreshToken;

  String? get accessToken => _accessToken;

  Future<void> setTokens(String access, String refresh) async {
    _accessToken = access;
    _refreshToken = refresh;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', access);
    await prefs.setString('refresh_token', refresh);
  }

  Future<void> loadTokens() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString('access_token');
    _refreshToken = prefs.getString('refresh_token');
  }

  Future<void> clearTokens() async {
    _accessToken = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }

  bool get hasToken => _accessToken != null;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };

  Future<http.Response> _executeWithRetry(Future<http.Response> Function() request) async {
    var res = await request();
    if (res.statusCode == 401) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        res = await request();
      }
    }
    return res;
  }

  Future<dynamic> get(String path, {Map<String, String>? params}) async {
    var uri = Uri.parse('${ApiConfig.baseUrl}$path');
    if (params != null) uri = uri.replace(queryParameters: params);
    final res = await _executeWithRetry(() => http.get(uri, headers: _headers));
    return _handle(res);
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final res = await _executeWithRetry(() => http.post(uri, headers: _headers, body: body != null ? jsonEncode(body) : null));
    return _handle(res);
  }

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final res = await _executeWithRetry(() => http.put(uri, headers: _headers, body: body != null ? jsonEncode(body) : null));
    return _handle(res);
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final res = await _executeWithRetry(() => http.patch(uri, headers: _headers, body: body != null ? jsonEncode(body) : null));
    return _handle(res);
  }

  Future<dynamic> delete(String path) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final res = await _executeWithRetry(() => http.delete(uri, headers: _headers));
    return _handle(res);
  }

  Future<dynamic> uploadFile(String path, String filePath, String filename) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    http.MultipartRequest buildRequest() {
      final r = http.MultipartRequest('POST', uri);
      r.headers['Authorization'] = 'Bearer $_accessToken';
      return r;
    }
    var request = buildRequest();
    request.files.add(await http.MultipartFile.fromPath('file', filePath, filename: filename));
    var streamed = await request.send();
    var res = await http.Response.fromStream(streamed);
    if (res.statusCode == 401) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        request = buildRequest();
        request.files.add(await http.MultipartFile.fromPath('file', filePath, filename: filename));
        streamed = await request.send();
        res = await http.Response.fromStream(streamed);
      }
    }
    return _handle(res);
  }

  Future<bool> _tryRefresh() async {
    if (_refreshToken == null) return false;
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/v1/auth/refresh');
      final res = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': _refreshToken}));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        await setTokens(data['access_token'] ?? '', data['refresh_token'] ?? '');
        return true;
      }
      await clearTokens();
    } catch (_) {
      await clearTokens();
    }
    return false;
  }

  dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    throw ApiException(res.statusCode, res.body);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => 'API Error $statusCode: $message';
}
