import 'package:flutter/material.dart';
import '../models/workspace.dart';
import '../services/api_service.dart';

class MemberProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  List<Member> _members = [];
  bool _loading = false;
  String? _error;

  List<Member> get members => _members;
  bool get loading => _loading;
  String? get error => _error;
  void clearError() { _error = null; notifyListeners(); }

  Future<void> loadMembers(String workspaceId) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/api/v1/workspaces/$workspaceId/members');
      _members = (data as List).map((e) => Member.fromJson(e)).toList();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load members';
    }
    _loading = false;
    notifyListeners();
  }

  Future<bool> invite(String workspaceId, String email, String role) async {
    _error = null;
    try {
      await _api.post('/api/v1/workspaces/$workspaceId/members', body: {'email': email, 'role': role});
      await loadMembers(workspaceId);
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to invite member';
      notifyListeners();
      return false;
    }
  }

  Future<bool> remove(String workspaceId, String userId) async {
    _error = null;
    try {
      await _api.delete('/api/v1/workspaces/$workspaceId/members/$userId');
      await loadMembers(workspaceId);
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to remove member';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateRole(String workspaceId, String userId, String role) async {
    _error = null;
    try {
      await _api.put('/api/v1/workspaces/$workspaceId/members/$userId', body: {'role': role});
      await loadMembers(workspaceId);
      return true;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to update role';
      notifyListeners();
      return false;
    }
  }
}
