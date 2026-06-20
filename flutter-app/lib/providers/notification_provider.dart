import 'package:flutter/material.dart';
import '../models/task.dart';
import '../services/api_service.dart';

class FeedTask {
  final String id;
  final String title;
  final String projectId;
  final String? projectName;
  final String workspaceId;
  final String status;
  final List<Comment> comments;

  FeedTask({
    required this.id,
    required this.title,
    required this.projectId,
    this.projectName,
    required this.workspaceId,
    required this.status,
    this.comments = const [],
  });

  factory FeedTask.fromJson(Map<String, dynamic> json) {
    return FeedTask(
      id: json['_id'] ?? '',
      title: json['title'] ?? '',
      projectId: json['project_id'] ?? '',
      projectName: json['project_name'],
      workspaceId: json['workspace_id'] ?? '',
      status: json['status'] ?? '',
      comments: (json['comments'] as List<dynamic>?)
              ?.map((e) => Comment.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class NotificationProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  List<FeedTask> _feedTasks = [];
  int _unreadCount = 0;
  bool _loading = false;
  String? _error;

  List<FeedTask> get feedTasks => _feedTasks;
  int get unreadCount => _unreadCount;
  bool get loading => _loading;
  String? get error => _error;
  void clearError() { _error = null; notifyListeners(); }

  Future<void> loadFeed() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/api/v1/feed/tasks');
      _feedTasks = (data as List).map((e) => FeedTask.fromJson(e)).toList();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load feed';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadUnreadCount() async {
    _error = null;
    try {
      final data = await _api.get('/api/v1/notifications/unread-count');
      _unreadCount = data['count'] ?? 0;
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load unread count';
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    _error = null;
    try {
      await _api.put('/api/v1/notifications/read-all');
      _unreadCount = 0;
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to mark all as read';
      notifyListeners();
    }
  }
}
