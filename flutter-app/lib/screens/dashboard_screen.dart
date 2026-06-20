import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/workspace_provider.dart';
import '../widgets/error_banner.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkspaceProvider>().loadWorkspaces();
    });
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Workspace'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.workspaces_outlined)), autofocus: true),
            const SizedBox(height: 12),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description', prefixIcon: Icon(Icons.description_outlined))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () async {
            Navigator.pop(ctx);
            final ws = await context.read<WorkspaceProvider>().create(nameCtrl.text.trim(), descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim());
            if (ws == null && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.read<WorkspaceProvider>().error ?? 'Failed to create workspace'), backgroundColor: Colors.red.shade400));
            }
          }, child: const Text('Create')),
        ],
      ),
    );
  }

  Color _avatarColor(String name) {
    final colors = [Colors.indigo, Colors.blue, Colors.teal, Colors.cyan, Colors.deepPurple, Colors.pink];
    return colors[name.hashCode.abs() % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final wsProvider = context.watch<WorkspaceProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workspaces'),
        actions: [
          if (auth.user != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
                    child: Text(
                      (auth.user!.email.isNotEmpty ? auth.user!.email[0] : '?').toUpperCase(),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.primary),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(auth.user!.email, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          IconButton(icon: const Icon(Icons.logout), onPressed: () { auth.logout(); Navigator.pushReplacementNamed(context, '/login'); }),
        ],
      ),
      body: Column(
        children: [
          if (wsProvider.error != null)
            ErrorBanner(
              message: wsProvider.error!,
              onRetry: () { wsProvider.clearError(); wsProvider.loadWorkspaces(); },
              onDismiss: () => wsProvider.clearError(),
            ),
          Expanded(
            child: wsProvider.loading
                ? const Center(child: CircularProgressIndicator())
                : wsProvider.workspaces.isEmpty
                    ? _buildEmptyState(theme)
                    : RefreshIndicator(
                  onRefresh: () => wsProvider.loadWorkspaces(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: wsProvider.workspaces.length,
                    itemBuilder: (_, i) {
                      final ws = wsProvider.workspaces[i];
                      final color = _avatarColor(ws.name);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pushNamed(context, '/workspace', arguments: ws.id),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 48, height: 48,
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.workspaces_outlined, color: color),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ws.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(Icons.people_outline, size: 14, color: Colors.grey.shade500),
                                          const SizedBox(width: 4),
                                          Text('${ws.members.length} members', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                                          if (ws.description != null) ...[
                                            const SizedBox(width: 12),
                                            Flexible(
                                              child: Text(ws.description!, style: TextStyle(fontSize: 13, color: Colors.grey.shade500), maxLines: 1, overflow: TextOverflow.ellipsis),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right, color: Colors.grey.shade400),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Workspace'),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.workspaces_outlined, size: 80, color: theme.colorScheme.primary.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text('No workspaces yet', style: theme.textTheme.titleLarge?.copyWith(color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Text('Create your first workspace to get started', style: TextStyle(color: Colors.grey.shade500)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showCreateDialog,
              icon: const Icon(Icons.add),
              label: const Text('Create Workspace'),
            ),
          ],
        ),
      ),
    );
  }
}
