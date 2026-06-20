import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/board_column.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../providers/board_provider.dart';
import '../providers/project_provider.dart';
import '../services/websocket_service.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_modal.dart';
import '../widgets/error_banner.dart';

class BoardScreen extends StatefulWidget {
  final String workspaceId;
  final String? initialProjectId;
  const BoardScreen({super.key, required this.workspaceId, this.initialProjectId});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  String? _selectedProjectId;
  bool _autoSelected = false;
  List<Participant> _participants = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialProjectId != null) {
      _selectedProjectId = widget.initialProjectId;
      _autoSelected = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<BoardProvider>().loadBoard(widget.workspaceId, widget.initialProjectId!);
        _loadParticipants(widget.initialProjectId!);
        WebSocketService().connect(widget.workspaceId);
      });
    }
  }

  Future<void> _loadParticipants(String projectId) async {
    final projectProv = context.read<ProjectProvider>();
    await projectProv.loadProject(widget.workspaceId, projectId);
    final proj = projectProv.currentProject;
    if (proj?.participants != null && mounted) {
      setState(() => _participants = proj!.participants!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectProvider>().projects;
    final board = context.watch<BoardProvider>();
    final theme = Theme.of(context);

    if (!_autoSelected && _selectedProjectId == null && projects.isNotEmpty) {
      _autoSelected = true;
      final pid = projects.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() => _selectedProjectId = pid);
        board.loadBoard(widget.workspaceId, pid);
        WebSocketService().connect(widget.workspaceId);
      });
    }

    if (_selectedProjectId == null) {
      return Center(
        child: projects.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.view_column_outlined, size: 64, color: theme.colorScheme.primary.withOpacity(0.3)),
                    const SizedBox(height: 12),
                    Text('No projects yet', style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey.shade600)),
                    const SizedBox(height: 4),
                    Text('Create a project from the Projects tab', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Select a project', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<String>(
                        value: null,
                        decoration: const InputDecoration(labelText: 'Project', prefixIcon: Icon(Icons.folder_outlined)),
                        items: projects.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedProjectId = val);
                            board.loadBoard(widget.workspaceId, val);
                            _loadParticipants(val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
      );
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            children: [
              Icon(Icons.folder_outlined, size: 18, color: Colors.grey.shade600),
              const SizedBox(width: 8),
              Text(board.projectName ?? 'Board', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const Spacer(),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  value: _selectedProjectId,
                  decoration: const InputDecoration(
                    labelText: 'Project',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    border: OutlineInputBorder(),
                  ),
                  items: projects.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedProjectId = val);
                      board.loadBoard(widget.workspaceId, val);
                      _loadParticipants(val);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        if (board.error != null)
          ErrorBanner(
            message: board.error!,
            onRetry: () { board.clearError(); board.loadBoard(widget.workspaceId, _selectedProjectId!); },
            onDismiss: () => board.clearError(),
          ),
        Expanded(
          child: board.loading
              ? const Center(child: CircularProgressIndicator())
              : board.columns.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.view_column_outlined, size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 12),
                            Text('No columns configured', style: TextStyle(color: Colors.grey.shade600)),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => board.loadBoard(widget.workspaceId, _selectedProjectId!),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(10),
                        itemCount: board.columns.length,
                        itemBuilder: (_, i) {
                          final col = board.columns[i];
                          final colTasks = board.getTasksByColumn(col.id);
                          return DragTarget<Task>(
                            onAcceptWithDetails: (details) {
                              board.moveTask(widget.workspaceId, _selectedProjectId!, details.data.id, col.id);
                            },
                            builder: (context, candidateData, rejectedData) {
                              final isHovering = candidateData.isNotEmpty;
                              return _ColumnWidget(
                                column: col,
                                tasks: colTasks,
                                workspaceId: widget.workspaceId,
                                projectId: _selectedProjectId!,
                                isHovering: isHovering,
                                onAddTask: () => _showCreateTaskDialog(col.id),
                                onEditColumn: () => _showEditColumnDialog(col),
                                participants: _participants,
                              );
                            },
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  void _showCreateTaskDialog(String columnId) {
    final titleCtrl = TextEditingController();
    String priority = 'medium';
    String? assignee;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.add_task, size: 20, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 10),
              const Text('New Task'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title', prefixIcon: Icon(Icons.title)), autofocus: true),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: priority,
                decoration: const InputDecoration(labelText: 'Priority', prefixIcon: Icon(Icons.flag_outlined)),
                items: ['low', 'medium', 'high', 'critical'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                onChanged: (v) { if (v != null) setDialogState(() => priority = v); },
              ),
              const SizedBox(height: 12),
              if (_participants.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: assignee,
                  decoration: const InputDecoration(labelText: 'Assignee', prefixIcon: Icon(Icons.person_outline)),
                  items: [const DropdownMenuItem(value: null, child: Text('Unassigned')), ..._participants.map((p) => DropdownMenuItem(value: p.userId, child: Text(p.userName)))],
                  onChanged: (v) { setDialogState(() => assignee = v); },
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              final data = <String, dynamic>{
                'title': titleCtrl.text.trim(),
                'priority': priority,
                'column_id': columnId,
                if (assignee != null) ...{
                  'assigned_to': assignee,
                  'assigned_to_name': _participants.firstWhere((p) => p.userId == assignee, orElse: () => Participant(userId: '', userName: '')).userName,
                },
              };
              final board = context.read<BoardProvider>();
              await board.createTask(widget.workspaceId, _selectedProjectId!, data);
              if (ctx.mounted) Navigator.pop(ctx);
            }, child: const Text('Create')),
          ],
        ),
      ),
    );
  }

  void _showEditColumnDialog(BoardColumn column) {
    final nameCtrl = TextEditingController(text: column.name);
    final wipCtrl = TextEditingController(text: column.wipLimit?.toString() ?? '');
    String color = column.color;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Edit Column'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.edit))),
                const SizedBox(height: 12),
                TextField(controller: wipCtrl, decoration: const InputDecoration(labelText: 'WIP Limit', prefixIcon: Icon(Icons.numbers), hintText: 'Leave empty for none'), keyboardType: TextInputType.number),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: color,
                  decoration: const InputDecoration(labelText: 'Color', prefixIcon: Icon(Icons.palette_outlined)),
                  items: ['#6B7280', '#EF4444', '#F97316', '#EAB308', '#22C55E', '#3B82F6', '#8B5CF6', '#EC4899'].map((c) {
                    final hex = c.replaceAll('#', '');
                    final colorVal = Color(int.parse('FF$hex', radix: 16));
                    return DropdownMenuItem(value: c, child: Row(children: [Container(width: 20, height: 20, decoration: BoxDecoration(color: colorVal, borderRadius: BorderRadius.circular(4))), const SizedBox(width: 8), Text(c)]));
                  }).toList(),
                  onChanged: (v) { if (v != null) setDialogState(() => color = v); },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(onPressed: () async {
              final boardProv = context.read<BoardProvider>();
              final data = <String, dynamic>{
                'name': nameCtrl.text.trim(),
                'color': color,
                if (wipCtrl.text.trim().isNotEmpty) 'wip_limit': int.tryParse(wipCtrl.text.trim()),
              };
              final api = boardProv.getApi();
              await api.put('/api/v1/workspaces/${widget.workspaceId}/columns/${column.id}', body: data);
              await boardProv.loadBoard(widget.workspaceId, _selectedProjectId!);
              if (ctx.mounted) Navigator.pop(ctx);
            }, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}

class _ColumnWidget extends StatelessWidget {
  final BoardColumn column;
  final List<Task> tasks;
  final String workspaceId;
  final String projectId;
  final bool isHovering;
  final VoidCallback onAddTask;
  final VoidCallback onEditColumn;
  final List<Participant> participants;

  const _ColumnWidget({
    required this.column,
    required this.tasks,
    required this.workspaceId,
    required this.projectId,
    this.isHovering = false,
    required this.onAddTask,
    required this.onEditColumn,
    this.participants = const [],
  });

  Color _parseColor(String hex) {
    hex = hex.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final colColor = _parseColor(column.color);
    final isWipExceeded = column.wipLimit != null && tasks.length > column.wipLimit!;
    final theme = Theme.of(context);

    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: isHovering ? Border.all(color: colColor, width: 2) : Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onLongPress: onEditColumn,
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colColor, colColor.withOpacity(0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onLongPress: onEditColumn,
                      child: Text(column.name, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14)),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${tasks.length}${column.wipLimit != null ? ' / ${column.wipLimit}' : ''}',
                      style: TextStyle(fontSize: 12, color: isWipExceeded ? Colors.yellow.shade200 : Colors.white, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: tasks.isEmpty
                ? GestureDetector(
                    onTap: onAddTask,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_circle_outline, size: 32, color: Colors.grey.shade300),
                          const SizedBox(height: 8),
                          const Text('No tasks', style: TextStyle(color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text('Tap to add', style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(6),
                    itemCount: tasks.length + 1,
                    itemBuilder: (_, i) {
                      if (i == tasks.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: OutlinedButton.icon(
                            onPressed: onAddTask,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add task', style: TextStyle(fontSize: 13)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colColor,
                              side: BorderSide(color: colColor.withOpacity(0.3)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        );
                      }
                      final task = tasks[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: LongPressDraggable<Task>(
                          data: task,
                          feedback: Material(
                            elevation: 8,
                            borderRadius: BorderRadius.circular(12),
                            shadowColor: colColor.withOpacity(0.3),
                            child: SizedBox(width: 260, child: TaskCard(task: task, columnColor: column.color, onTap: () {})),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.3,
                            child: TaskCard(task: task, columnColor: column.color, onTap: () {}, isDragging: true),
                          ),
                          onDragStarted: () => HapticFeedback.mediumImpact(),
                          child: TaskCard(
                            task: task,
                            columnColor: column.color,
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                              ),
                              builder: (_) => TaskDetailModal(
                                task: task,
                                workspaceId: workspaceId,
                                projectId: projectId,
                                participants: participants,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
