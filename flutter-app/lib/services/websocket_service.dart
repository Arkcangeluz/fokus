import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import '../config/api_config.dart';
import 'api_service.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._();
  factory WebSocketService() => _instance;
  WebSocketService._();

  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>>? _controller;
  Timer? _reconnectTimer;
  String? _currentWorkspaceId;
  bool _connected = false;

  Stream<Map<String, dynamic>>? get events => _controller?.stream;
  bool get isConnected => _connected;

  void connect(String workspaceId) {
    if (_currentWorkspaceId == workspaceId && _connected) return;
    _currentWorkspaceId = workspaceId;
    _controller?.close();
    _controller = StreamController<Map<String, dynamic>>.broadcast();
    _doConnect();
  }

  Future<void> _doConnect() async {
    if (_currentWorkspaceId == null) return;
    final api = ApiService();
    await api.loadTokens();
    final token = api.accessToken ?? '';
    if (token.isEmpty) {
      _scheduleReconnect();
      return;
    }
    final uri = Uri.parse('${ApiConfig.wsUrl}/api/v1/ws/$_currentWorkspaceId?token=$token');
    try {
      _channel = IOWebSocketChannel.connect(uri);
      _connected = true;
      _channel!.stream.listen(
        (data) {
          try {
            final msg = jsonDecode(data as String) as Map<String, dynamic>;
            _controller?.add(msg);
          } catch (_) {}
        },
        onDone: () {
          _connected = false;
          _scheduleReconnect();
        },
        onError: (_) {
          _connected = false;
          _scheduleReconnect();
        },
      );
    } catch (_) {
      _connected = false;
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), _doConnect);
  }

  void disconnect() {
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _connected = false;
    _controller?.close();
    _currentWorkspaceId = null;
  }
}
