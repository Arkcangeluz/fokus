import 'dart:async';
import 'package:flutter/material.dart';
import '../models/board_column.dart';
import '../models/task.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';

class BoardProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  List<BoardColumn> _columns = [];
  List<Task> _tasks = [];
  bool _loading = false;
  String? _error;
  String? _projectName;
  String? _currentWorkspaceId;
  String? _currentProjectId;
  StreamSubscription<Map<String, dynamic>>? _wsSubscription;

  List<BoardColumn> get columns => _columns;
  List<Task> get tasks => _tasks;
  bool get loading => _loading;
  String? get error => _error;
  String? get projectName => _projectName;
  void clearError() { _error = null; notifyListeners(); }

  ApiService getApi() => _api;

  List<Task> getTasksByColumn(String columnId) => _tasks.where((t) => t.columnId == columnId).toList();

  void _subscribeToWs() {
    _wsSubscription?.cancel();
    final ws = WebSocketService();
    final events = ws.events;
    if (events == null) return;
    _wsSubscription = events.listen((event) {
      final type = event['type'] as String?;
      final eventName = event['event'] as String?;
      if (type == null || eventName == null) return;
      final wsId = event['workspace_id'] as String?;
      final projId = event['project_id'] as String?;
      if (wsId != _currentWorkspaceId || (projId != null && projId != _currentProjectId)) return;
      if (type == 'task_event' && ['created', 'updated', 'moved', 'archived', 'unarchived', 'comment_added', 'attachment_added', 'attachment_removed'].contains(eventName)) {
        refreshTasks(_currentWorkspaceId!, _currentProjectId!);
      } else if (type == 'column_event') {
        _reloadColumns();
      }
    });
  }

  Future<void> _reloadColumns() async {
    if (_currentWorkspaceId == null || _currentProjectId == null) return;
    _error = null;
    try {
      final data = await _api.get('/api/v1/workspaces/$_currentWorkspaceId/columns', params: {'project_id': _currentProjectId!});
      _columns = (data as List).map((e) => BoardColumn.fromJson(e)).toList();
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to reload columns';
      notifyListeners();
    }
  }

  Future<void> loadBoard(String workspaceId, String projectId) async {
    _currentWorkspaceId = workspaceId;
    _currentProjectId = projectId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.get('/api/v1/workspaces/$workspaceId/columns', params: {'project_id': projectId}),
        _api.get('/api/v1/workspaces/$workspaceId/projects/$projectId'),
        _api.get('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks'),
      ]);
      _columns = (results[0] as List).map((e) => BoardColumn.fromJson(e)).toList();
      _projectName = (results[1] as Map)['name']?.toString();
      _tasks = (results[2] as List).map((e) => Task.fromJson(e)).toList();
      _subscribeToWs();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load board';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> moveTask(String workspaceId, String projectId, String taskId, String columnId) async {
    _error = null;
    try {
      await _api.patch('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks/$taskId/move', body: {'column_id': columnId});
      await refreshTasks(workspaceId, projectId);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to move task';
      notifyListeners();
    }
  }

  Future<Task?> createTask(String workspaceId, String projectId, Map<String, dynamic> data) async {
    _error = null;
    try {
      final result = await _api.post('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks', body: data);
      await refreshTasks(workspaceId, projectId);
      return Task.fromJson(result);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to create task';
      notifyListeners();
      return null;
    }
  }

  Future<Task?> updateTask(String workspaceId, String projectId, String taskId, Map<String, dynamic> data) async {
    _error = null;
    try {
      final result = await _api.put('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks/$taskId', body: data);
      await refreshTasks(workspaceId, projectId);
      return Task.fromJson(result);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to update task';
      notifyListeners();
      return null;
    }
  }

  Future<Task?> archiveTask(String workspaceId, String projectId, String taskId) async {
    _error = null;
    try {
      final result = await _api.patch('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks/$taskId/archive');
      await refreshTasks(workspaceId, projectId);
      return Task.fromJson(result);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to archive task';
      notifyListeners();
      return null;
    }
  }

  Future<void> refreshTasks(String workspaceId, String projectId) async {
    _error = null;
    try {
      final data = await _api.get('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks');
      _tasks = (data as List).map((e) => Task.fromJson(e)).toList();
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to refresh tasks';
      notifyListeners();
    }
  }

  Future<Task?> addComment(String workspaceId, String projectId, String taskId, String content) async {
    _error = null;
    try {
      final result = await _api.post('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks/$taskId/comments', body: {'content': content});
      await refreshTasks(workspaceId, projectId);
      return Task.fromJson(result);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to add comment';
      notifyListeners();
      return null;
    }
  }

  Future<Task?> uploadAttachment(String workspaceId, String projectId, String taskId, String filePath, String filename) async {
    _error = null;
    try {
      final result = await _api.uploadFile('/api/v1/workspaces/$workspaceId/projects/$projectId/tasks/$taskId/attachments', filePath, filename);
      await refreshTasks(workspaceId, projectId);
      return Task.fromJson(result);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to upload attachment';
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    super.dispose();
  }
}
