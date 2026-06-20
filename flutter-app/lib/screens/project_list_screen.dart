import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../providers/project_provider.dart';
import '../providers/workspace_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/member_provider.dart';
import '../widgets/error_banner.dart';
import 'board_screen.dart';

class ProjectListScreen extends StatelessWidget {
  final String workspaceId;
  const ProjectListScreen({super.key, required this.workspaceId});

  void _showParticipantsDialog(BuildContext context, Project project) {
    final members = context.read<MemberProvider>().members;
    final participants = project.participants ?? [];
    final isOwner = context.read<WorkspaceProvider>().currentWorkspace?.ownerId == context.read<AuthProvider>().user?.id;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.people, size: 18, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 10),
          Text('Participants', style: const TextStyle(fontSize: 16)),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text('Current participants', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 8),
              ...participants.map((p) => ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: p.role == 'owner' ? Colors.amber.withOpacity(0.2) : Colors.blue.withOpacity(0.1),
                  child: Text(p.userName[0].toUpperCase(), style: TextStyle(fontSize: 12, color: p.role == 'owner' ? Colors.amber.shade700 : Colors.blue)),
                ),
                title: Text(p.userName, style: const TextStyle(fontSize: 13)),
                subtitle: Text(p.role, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                trailing: isOwner && p.role != 'owner'
                    ? IconButton(
                        icon: const Icon(Icons.remove_circle, color: Colors.red, size: 20),
                        onPressed: () {
                          final updated = participants.where((x) => x.userId != p.userId).map((x) => x.toJson()).toList();
                          context.read<ProjectProvider>().updateParticipants(workspaceId, project.id, updated);
                          Navigator.pop(ctx);
                        },
                      )
                    : null,
              )),
              if (isOwner && members.where((m) => !participants.any((p) => p.userId == m.userId)).isNotEmpty) ...[
                const Divider(),
                const Text('Add member', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 4),
                ...members
                    .where((m) => !participants.any((p) => p.userId == m.userId))
                    .map((m) => ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          leading: CircleAvatar(radius: 14, child: Icon(Icons.person, size: 16)),
                          title: Text(m.fullName ?? m.email, style: const TextStyle(fontSize: 13)),
                          subtitle: Text(m.email, style: const TextStyle(fontSize: 11)),
                          trailing: TextButton(
                            onPressed: () {
                              final updated = [...participants.map((x) => x.toJson()), {'user_id': m.userId, 'user_name': m.fullName ?? m.email, 'role': 'member'}];
                              context.read<ProjectProvider>().updateParticipants(workspaceId, project.id, updated);
                              Navigator.pop(ctx);
                            },
                            child: const Text('Add'),
                          ),
                        )),
              ],
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  Color _projectColor(String name) {
    final colors = [Colors.indigo, Colors.blue, Colors.teal, Colors.cyan, Colors.deepPurple, Colors.pink];
    return colors[name.hashCode.abs() % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectProvider>().projects;
    final wsProv = context.watch<WorkspaceProvider>();
    final auth = context.watch<AuthProvider>();
    final isOwner = wsProv.currentWorkspace?.ownerId == auth.user?.id;
    final theme = Theme.of(context);

    return Scaffold(
      body: Column(
        children: [
          if (context.watch<ProjectProvider>().error != null)
            ErrorBanner(
              message: context.watch<ProjectProvider>().error!,
              onRetry: () { context.read<ProjectProvider>().clearError(); context.read<ProjectProvider>().loadProjects(workspaceId); },
              onDismiss: () => context.read<ProjectProvider>().clearError(),
            ),
          Expanded(
            child: projects.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.folder_open_outlined, size: 64, color: theme.colorScheme.primary.withOpacity(0.3)),
                    const SizedBox(height: 12),
                    Text('No projects', style: TextStyle(color: Colors.grey.shade600)),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => context.read<ProjectProvider>().loadProjects(workspaceId),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                itemCount: projects.length,
                itemBuilder: (_, i) {
                  final p = projects[i];
                  final color = _projectColor(p.name);
                  final participantCount = p.participants?.length ?? 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoardScreen(workspaceId: workspaceId, initialProjectId: p.id))),
                      onLongPress: isOwner ? () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            title: const Text('Delete project?'),
                            content: Text('Delete "${p.name}"? This action cannot be undone.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete', style: TextStyle(color: Colors.white))),
                            ],
                          ),
                        );
                        if (confirm == true && context.mounted) {
                          final ok = await context.read<ProjectProvider>().delete(workspaceId, p.id);
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(ok ? 'Project deleted' : context.read<ProjectProvider>().error ?? 'Failed to delete project'),
                            backgroundColor: ok ? null : Colors.red.shade400,
                          ));
                        }
                      } : null,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 44, height: 44,
                              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                              child: Icon(Icons.folder_outlined, color: color),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                                  if (p.description != null || participantCount > 0) ...[
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        if (participantCount > 0) ...[
                                          Icon(Icons.people_outline, size: 12, color: Colors.grey.shade500),
                                          const SizedBox(width: 3),
                                          Text('$participantCount', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                                          const SizedBox(width: 8),
                                        ],
                                        if (p.description != null)
                                          Flexible(child: Text(p.description!, style: TextStyle(fontSize: 12, color: Colors.grey.shade400), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.people_outline, size: 20, color: Colors.grey.shade400),
                              onPressed: () => _showParticipantsDialog(context, p),
                              tooltip: 'Participants',
                            ),
                            Icon(Icons.chevron_right, color: Colors.grey.shade300),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ),
      ],
    ),
    floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: () {
                final nameCtrl = TextEditingController();
                final descCtrl = TextEditingController();
                showDialog(context: context, builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  title: const Text('New Project'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.folder_outlined)), autofocus: true),
                    const SizedBox(height: 12),
                    TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description', prefixIcon: Icon(Icons.description_outlined))),
                  ]),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(onPressed: () async { Navigator.pop(ctx); final ok = await context.read<ProjectProvider>().create(workspaceId, nameCtrl.text.trim(), descCtrl.text.trim()); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Project created' : context.read<ProjectProvider>().error ?? 'Failed to create project'), backgroundColor: ok ? null : Colors.red.shade400)); }, child: const Text('Create')),
                  ],
                ));
              },
              icon: const Icon(Icons.add),
              label: const Text('New Project'),
            )
          : null,
    );
  }
}
