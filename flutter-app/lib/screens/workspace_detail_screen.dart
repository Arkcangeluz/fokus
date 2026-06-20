import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/workspace.dart';
import '../providers/auth_provider.dart';
import '../providers/workspace_provider.dart';
import '../providers/project_provider.dart';
import '../providers/member_provider.dart';
import '../providers/notification_provider.dart';
import 'board_screen.dart';
import 'project_list_screen.dart';
import 'members_screen.dart';
import 'metrics_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import '../widgets/error_banner.dart';

class WorkspaceDetailScreen extends StatefulWidget {
  const WorkspaceDetailScreen({super.key});
  @override
  State<WorkspaceDetailScreen> createState() => _WorkspaceDetailScreenState();
}

class _WorkspaceDetailScreenState extends State<WorkspaceDetailScreen> {
  int _currentIndex = 0;
  String _workspaceId = '';
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String) {
      _workspaceId = args;
      _loaded = true;
      final wsProv = context.read<WorkspaceProvider>();
      wsProv.loadWorkspace(_workspaceId);
      context.read<ProjectProvider>().loadProjects(_workspaceId);
      context.read<MemberProvider>().loadMembers(_workspaceId);
      context.read<NotificationProvider>().loadFeed();
      context.read<NotificationProvider>().loadUnreadCount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wsProv = context.watch<WorkspaceProvider>();
    final ws = wsProv.currentWorkspace;
    final auth = context.watch<AuthProvider>();
    final isOwner = ws?.ownerId == auth.user?.id;
    final notif = context.watch<NotificationProvider>();

    if (!_loaded || _workspaceId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Workspace')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final pages = <Widget>[
      _buildOverview(ws, isOwner, notif),
      BoardScreen(workspaceId: _workspaceId),
      ProjectListScreen(workspaceId: _workspaceId),
      MembersScreen(workspaceId: _workspaceId),
      _buildMorePage(notif),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(ws?.name ?? 'Workspace'),
        actions: [
          if (isOwner)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(workspaceId: _workspaceId))),
            ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.view_column_outlined), selectedIcon: Icon(Icons.view_column), label: 'Board'),
          NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Projects'),
          NavigationDestination(icon: Icon(Icons.people_outlined), selectedIcon: Icon(Icons.people), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.more_horiz), selectedIcon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }

  Widget _buildOverview(Workspace? ws, bool isOwner, NotificationProvider notif) {
    final projects = context.watch<ProjectProvider>().projects;
    final members = context.watch<MemberProvider>().members;
    final wsProv = context.watch<WorkspaceProvider>();
    final projectProv = context.watch<ProjectProvider>();
    final memberProv = context.watch<MemberProvider>();
    final theme = Theme.of(context);

    return Column(
      children: [
        if (wsProv.error != null)
          ErrorBanner(
            message: wsProv.error!,
            onRetry: () { wsProv.clearError(); wsProv.loadWorkspace(_workspaceId); },
            onDismiss: () => wsProv.clearError(),
          ),
        if (projectProv.error != null)
          ErrorBanner(
            message: projectProv.error!,
            onRetry: () { projectProv.clearError(); projectProv.loadProjects(_workspaceId); },
            onDismiss: () => projectProv.clearError(),
          ),
        if (memberProv.error != null)
          ErrorBanner(
            message: memberProv.error!,
            onRetry: () { memberProv.clearError(); memberProv.loadMembers(_workspaceId); },
            onDismiss: () => memberProv.clearError(),
          ),
        Expanded(
          child: RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          context.read<WorkspaceProvider>().loadWorkspace(_workspaceId),
          context.read<ProjectProvider>().loadProjects(_workspaceId),
          context.read<MemberProvider>().loadMembers(_workspaceId),
          context.read<NotificationProvider>().loadFeed(),
          context.read<NotificationProvider>().loadUnreadCount(),
        ]);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ws?.description != null && ws!.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(ws.description!, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
              ),
            Row(
              children: [
                Expanded(child: _StatCard(title: 'Projects', value: '${projects.length}', icon: Icons.folder_outlined, color: theme.colorScheme.primary)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard(title: 'Members', value: '${members.length}', icon: Icons.people_outlined, color: Colors.teal)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard(title: 'Unread', value: '${notif.unreadCount}', icon: Icons.notifications_outlined, color: Colors.orange)),
              ],
            ),
            const SizedBox(height: 24),
            Text('Quick Actions', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            _QuickActionCard(
              icon: Icons.bar_chart_outlined,
              title: 'Metrics',
              subtitle: 'View CFD, cycle time & throughput',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MetricsScreen(workspaceId: _workspaceId))),
            ),
            const SizedBox(height: 8),
            _QuickActionCard(
              icon: Icons.notifications_outlined,
              title: 'Notifications',
              subtitle: notif.unreadCount > 0 ? '${notif.unreadCount} unread notifications' : 'No unread notifications',
              badge: notif.unreadCount > 0 ? '${notif.unreadCount}' : null,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen())),
            ),
            if (isOwner) ...[
              const SizedBox(height: 8),
              _QuickActionCard(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Manage workspace configuration',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(workspaceId: _workspaceId))),
              ),
            ],
          ],
        ),
      ),
    ),
    ),
  ],
);
  }

  Widget _buildMorePage(NotificationProvider notif) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _QuickActionCard(
          icon: Icons.bar_chart_outlined,
          title: 'Metrics',
          subtitle: 'CFD, Cycle Time & Throughput',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MetricsScreen(workspaceId: _workspaceId))),
        ),
        const SizedBox(height: 8),
        _QuickActionCard(
          icon: Icons.notifications_outlined,
          title: 'Notifications',
          subtitle: notif.unreadCount > 0 ? '${notif.unreadCount} unread' : 'No new notifications',
          badge: notif.unreadCount > 0 ? '${notif.unreadCount}' : null,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen())),
        ),
        const SizedBox(height: 8),
        _QuickActionCard(
          icon: Icons.settings_outlined,
          title: 'Settings',
          subtitle: 'Server config, logout',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(workspaceId: _workspaceId))),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: badge != null
            ? Badge(label: Text(badge!), child: const Icon(Icons.chevron_right))
            : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
