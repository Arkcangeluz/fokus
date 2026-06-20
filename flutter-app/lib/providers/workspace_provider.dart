import 'package:flutter/material.dart';
import '../models/workspace.dart';
import '../services/api_service.dart';

class WorkspaceProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  List<Workspace> _workspaces = [];
  Workspace? _currentWorkspace;
  bool _loading = false;
  String? _error;

  List<Workspace> get workspaces => _workspaces;
  Workspace? get currentWorkspace => _currentWorkspace;
  bool get loading => _loading;
  String? get error => _error;
  void clearError() { _error = null; notifyListeners(); }

  Future<void> loadWorkspaces() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/api/v1/workspaces');
      _workspaces = (data as List).map((e) => Workspace.fromJson(e)).toList();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load workspaces';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadWorkspace(String id) async {
    _error = null;
    try {
      final data = await _api.get('/api/v1/workspaces/$id');
      _currentWorkspace = Workspace.fromJson(data);
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load workspace';
      notifyListeners();
    }
  }

  Future<Workspace?> create(String name, String? description) async {
    _error = null;
    try {
      final data = await _api.post('/api/v1/workspaces', body: CreateWorkspaceRequest(name: name, description: description).toJson());
      final ws = Workspace.fromJson(data);
      _workspaces.add(ws);
      notifyListeners();
      return ws;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to create workspace';
      notifyListeners();
      return null;
    }
  }

  Future<bool> delete(String id) async {
    _error = null;
    try {
      await _api.delete('/api/v1/workspaces/$id');
      _workspaces.removeWhere((w) => w.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to delete workspace';
      notifyListeners();
      return false;
    }
  }

  bool isOwner(String workspaceId, String userId) {
    final ws = _workspaces.firstWhere((w) => w.id == workspaceId, orElse: () => _currentWorkspace ?? Workspace(id: '', name: '', ownerId: ''));
    return ws.ownerId == userId;
  }
}
