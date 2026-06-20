import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../providers/board_provider.dart';

class TaskDetailModal extends StatefulWidget {
  final Task task;
  final String workspaceId;
  final String projectId;
  final List<Participant> participants;

  const TaskDetailModal({
    super.key,
    required this.task,
    required this.workspaceId,
    required this.projectId,
    this.participants = const [],
  });

  @override
  State<TaskDetailModal> createState() => _TaskDetailModalState();
}

class _TaskDetailModalState extends State<TaskDetailModal> {
  late Task _task;
  late TextEditingController _titleCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _commentCtrl;
  late TextEditingController _checklistCtrl;
  bool _editingTitle = false;
  bool _editingDesc = false;
  bool _showActivity = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
    _titleCtrl = TextEditingController(text: _task.title);
    _descCtrl = TextEditingController(text: _task.description ?? '');
    _commentCtrl = TextEditingController();
    _checklistCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _commentCtrl.dispose();
    _checklistCtrl.dispose();
    super.dispose();
  }

  void _showError(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red.shade400));
  }

  Future<void> _update(Map<String, dynamic> data) async {
    final board = context.read<BoardProvider>();
    final result = await board.updateTask(widget.workspaceId, widget.projectId, _task.id, data);
    if (result != null && mounted) {
      setState(() => _task = result);
    } else if (mounted && board.error != null) {
      _showError(board.error!);
    }
  }

  Future<void> _addComment() async {
    if (_commentCtrl.text.trim().isEmpty) return;
    final board = context.read<BoardProvider>();
    final result = await board.addComment(widget.workspaceId, widget.projectId, _task.id, _commentCtrl.text.trim());
    if (result != null && mounted) {
      setState(() => _task = result);
      _commentCtrl.clear();
    } else if (mounted && board.error != null) {
      _showError(board.error!);
    }
  }

  Future<void> _uploadFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.path == null) return;
    setState(() => _uploading = true);
    final board = context.read<BoardProvider>();
    final updated = await board.uploadAttachment(widget.workspaceId, widget.projectId, _task.id, file.path!, file.name);
    if (updated != null && mounted) {
      setState(() => _task = updated);
    } else if (mounted && board.error != null) {
      _showError(board.error!);
    }
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _archive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Archive Task'),
        content: const Text('This task will be archived and hidden from the board.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Archive')),
        ],
      ),
    );
    if (confirmed == true) {
      final board = context.read<BoardProvider>();
      await board.archiveTask(widget.workspaceId, widget.projectId, _task.id);
      if (board.error != null && mounted) {
        _showError(board.error!);
      } else if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkedCount = _task.checklist.where((c) => c.checked).length;
    final totalChecklist = _task.checklist.length;
    final progress = totalChecklist > 0 ? checkedCount / totalChecklist : 0.0;
    final board = context.watch<BoardProvider>();
    final columns = board.columns;
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollCtrl) => SingleChildScrollView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            _editingTitle
                ? TextField(controller: _titleCtrl, decoration: const InputDecoration(border: OutlineInputBorder()), autofocus: true,
                    onSubmitted: (_) async { await _update({'title': _titleCtrl.text}); if (mounted) setState(() => _editingTitle = false); })
                : InkWell(
                    onTap: () => setState(() => _editingTitle = true),
                    child: Text(_task.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
            const SizedBox(height: 8),
            _editingDesc
                ? TextField(controller: _descCtrl, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Add description'), maxLines: 3,
                    onSubmitted: (_) async { await _update({'description': _descCtrl.text.isEmpty ? null : _descCtrl.text}); if (mounted) setState(() => _editingDesc = false); })
                : InkWell(
                    onTap: () => setState(() => _editingDesc = true),
                    child: Row(
                      children: [
                        Expanded(child: Text(_task.description ?? '+ Add description',
                          style: TextStyle(color: _task.description != null ? null : Colors.grey.shade400, fontSize: 13))),
                      ],
                    ),
                  ),
            const SizedBox(height: 16),
            _buildSection('Details', Icons.tune_outlined, [
              Row(children: [
                Expanded(child: DropdownButtonFormField<String>(
                  value: _task.priority,
                  decoration: const InputDecoration(labelText: 'Priority', isDense: true),
                  items: ['low', 'medium', 'high', 'critical'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                  onChanged: (v) { if (v != null) _update({'priority': v}); },
                )),
                const SizedBox(width: 10),
                Expanded(child: DropdownButtonFormField<String>(
                  value: _task.serviceClass,
                  decoration: const InputDecoration(labelText: 'Service', isDense: true),
                  items: ['standard', 'fixed_date', 'expedite'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) { if (v != null) _update({'service_class': v}); },
                )),
              ]),
              const SizedBox(height: 12),
              if (widget.participants.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _task.assignedTo,
                  decoration: const InputDecoration(labelText: 'Assignee', isDense: true, prefixIcon: Icon(Icons.person_outline, size: 18)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Unassigned')),
                    ...widget.participants.map((p) => DropdownMenuItem(value: p.userId, child: Text(p.userName))),
                  ],
                  onChanged: (v) {
                    final name = v != null ? widget.participants.firstWhere((p) => p.userId == v, orElse: () => Participant(userId: '', userName: '')).userName : null;
                    _update({'assigned_to': v, if (name != null && name.isNotEmpty) 'assigned_to_name': name});
                  },
                ),
              if (widget.participants.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _task.columnId,
                  decoration: const InputDecoration(labelText: 'Move to column', isDense: true, prefixIcon: Icon(Icons.arrow_forward, size: 18)),
                  items: columns.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (v) {
                    if (v != null && v != _task.columnId) {
                      context.read<BoardProvider>().moveTask(widget.workspaceId, widget.projectId, _task.id, v);
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
              InkWell(
                onTap: () async {
                  final date = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2030));
                  if (date != null) _update({'due_date': date.toIso8601String()});
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Due Date', isDense: true, prefixIcon: Icon(Icons.calendar_today, size: 18)),
                  child: Text(_task.dueDate?.substring(0, 10) ?? 'Set date', style: TextStyle(color: _task.dueDate != null ? null : Colors.grey.shade400)),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            if (widget.participants.isNotEmpty)
              _buildSection('Followers', Icons.people_outline, [
                ...widget.participants.map((p) {
                  final isFollower = _task.followers.any((f) => f.userId == p.userId);
                  return CheckboxListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    value: isFollower,
                    title: Text(p.userName, style: const TextStyle(fontSize: 13)),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (v) {
                      final updatedFollowers = v == true
                          ? [..._task.followers, Follower(userId: p.userId, userName: p.userName)]
                          : _task.followers.where((f) => f.userId != p.userId).toList();
                      _update({'followers': updatedFollowers.map((f) => f.toJson()).toList()});
                    },
                  );
                }),
              ]),
            _buildSection('Checklist', Icons.checklist_outlined, [
              if (totalChecklist > 0) ...[
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: Colors.grey.shade200,
                        color: progress == 1.0 ? Colors.green : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('$checkedCount/$totalChecklist', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                ]),
                const SizedBox(height: 8),
              ],
              ...(_task.checklist.map((item) => CheckboxListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                value: item.checked,
                title: Text(item.text, style: TextStyle(
                  decoration: item.checked ? TextDecoration.lineThrough : null,
                  color: item.checked ? Colors.grey : null,
                  fontSize: 13,
                )),
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (v) {
                  final updated = _task.checklist.map((i) => i.id == item.id ? ChecklistItem(id: i.id, text: i.text, checked: v ?? false) : i).toList();
                  _update({'checklist': updated.map((e) => e.toJson()).toList()});
                },
                secondary: IconButton(
                  icon: Icon(Icons.close, size: 16, color: Colors.grey.shade400),
                  onPressed: () {
                    final updated = _task.checklist.where((i) => i.id != item.id).toList();
                    _update({'checklist': updated.map((e) => e.toJson()).toList()});
                  },
                ),
              ))),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _checklistCtrl,
                      decoration: const InputDecoration(hintText: '+ Add item', isDense: true, border: OutlineInputBorder()),
                      onSubmitted: (v) {
                        if (v.trim().isEmpty) return;
                        final newItem = ChecklistItem(id: DateTime.now().millisecondsSinceEpoch.toString(), text: v.trim());
                        final updated = [..._task.checklist, newItem];
                        _update({'checklist': updated.map((e) => e.toJson()).toList()});
                        _checklistCtrl.clear();
                      },
                    ),
                  ),
                ],
              ),
            ]),
            const SizedBox(height: 12),
            _buildSection('Attachments', Icons.attach_file_outlined, [
              if (_task.attachments.isNotEmpty)
                ...(_task.attachments.map((a) => ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  leading: Icon(Icons.insert_drive_file_outlined, size: 20, color: theme.colorScheme.primary),
                  title: Text(a.filename, style: const TextStyle(fontSize: 13)),
                  subtitle: Text(a.uploadedByName, style: const TextStyle(fontSize: 11)),
                  trailing: IconButton(
                    icon: Icon(Icons.close, size: 16, color: Colors.grey.shade400),
                    onPressed: () async {
                      try {
                        final api = context.read<BoardProvider>().getApi();
                        await api.delete('/api/v1/workspaces/${widget.workspaceId}/projects/${widget.projectId}/tasks/${_task.id}/attachments/${a.id}');
                        if (mounted) setState(() { _task.attachments.removeWhere((x) => x.id == a.id); });
                      } catch (e) {
                        if (mounted) _showError('Failed to delete attachment');
                      }
                    },
                  ),
                ))),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _uploading ? null : _uploadFile,
                  icon: _uploading
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.upload, size: 16),
                  label: Text(_uploading ? 'Uploading...' : 'Upload file'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            _buildSection('Comments', Icons.chat_outlined, [
              if (_task.comments.isNotEmpty)
                ...(_task.comments.reversed.map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                          child: Text(c.userName[0].toUpperCase(), style: TextStyle(fontSize: 10, color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        Text(c.userName, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                        const Spacer(),
                        if (c.createdAt != null)
                          Text(c.createdAt!.substring(0, 10), style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                      ]),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.only(left: 26),
                        child: Text(c.content, style: const TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ))),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentCtrl,
                      decoration: const InputDecoration(hintText: 'Add comment', isDense: true, border: OutlineInputBorder()),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _addComment(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _addComment,
                    icon: const Icon(Icons.send, size: 18),
                    style: IconButton.styleFrom(backgroundColor: theme.colorScheme.primary),
                  ),
                ],
              ),
            ]),
            const SizedBox(height: 12),
            _buildSection('Activity', Icons.history_outlined, [
              TextButton.icon(
                onPressed: () => setState(() => _showActivity = !_showActivity),
                icon: Icon(_showActivity ? Icons.expand_less : Icons.expand_more, size: 18),
                label: Text(_showActivity ? 'Hide activity' : 'Show activity'),
              ),
              if (_showActivity && _task.activityLog.isNotEmpty)
                ...(_task.activityLog.reversed.map((ev) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.circle, size: 6, color: Colors.grey.shade300),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            children: [
                              TextSpan(text: ev.userName, style: const TextStyle(fontWeight: FontWeight.w500)),
                              TextSpan(text: ' ${ev.action}'),
                              if (ev.fromColumn != null)
                                TextSpan(text: ' from ${ev.fromColumn} to ${ev.toColumn ?? ''}'),
                              if (ev.detail != null) TextSpan(text: ' ${ev.detail}'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ))),
            ]),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _archive,
                icon: const Icon(Icons.archive_outlined, size: 18),
                label: const Text('Archive Task'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}
