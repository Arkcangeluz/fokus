import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const String _hostKey = 'api_host';
  static const String _portKey = 'api_port';
  static const String defaultHost = '192.168.100.134';
  static const String defaultPort = '8000';

  static String _host = defaultHost;
  static String _port = defaultPort;

  static String get host => _host;
  static String get port => _port;
  static String get baseUrl => 'http://$_host:$_port';
  static String get wsUrl => 'ws://$_host:$_port';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _host = prefs.getString(_hostKey) ?? defaultHost;
    _port = prefs.getString(_portKey) ?? defaultPort;
  }

  static Future<void> save(String host, String port) async {
    _host = host;
    _port = port;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_hostKey, host);
    await prefs.setString(_portKey, port);
  }
}
