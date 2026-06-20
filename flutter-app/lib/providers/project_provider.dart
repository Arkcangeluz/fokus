import 'package:flutter/material.dart';
import '../models/project.dart';
import '../services/api_service.dart';

class ProjectProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  List<Project> _projects = [];
  Project? _currentProject;
  bool _loading = false;
  String? _error;

  List<Project> get projects => _projects;
  Project? get currentProject => _currentProject;
  bool get loading => _loading;
  String? get error => _error;
  void clearError() { _error = null; notifyListeners(); }

  Future<void> loadProjects(String workspaceId) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/api/v1/workspaces/$workspaceId/projects');
      _projects = (data as List).map((e) => Project.fromJson(e)).toList();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load projects';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> loadProject(String workspaceId, String projectId) async {
    _error = null;
    try {
      final data = await _api.get('/api/v1/workspaces/$workspaceId/projects/$projectId');
      _currentProject = Project.fromJson(data);
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load project';
      notifyListeners();
    }
  }

  Future<bool> create(String workspaceId, String name, String? description) async {
    _error = null;
    try {
      await _api.post('/api/v1/workspaces/$workspaceId/projects', body: {'name': name, if (description != null) 'description': description});
      await loadProjects(workspaceId);
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to create project';
      notifyListeners();
      return false;
    }
  }

  Future<bool> delete(String workspaceId, String projectId) async {
    _error = null;
    try {
      await _api.delete('/api/v1/workspaces/$workspaceId/projects/$projectId');
      _projects.removeWhere((p) => p.id == projectId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to delete project';
      notifyListeners();
      return false;
    }
  }

  Future<void> updateParticipants(String workspaceId, String projectId, List<Map<String, dynamic>> participants) async {
    _error = null;
    try {
      await _api.patch('/api/v1/workspaces/$workspaceId/projects/$projectId/participants', body: {'participants': participants});
      await loadProject(workspaceId, projectId);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to update participants';
      notifyListeners();
    }
  }
}
