import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/notification_provider.dart';
import '../widgets/error_banner.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationProvider>().loadFeed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final notif = context.watch<NotificationProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notif.feedTasks.isNotEmpty)
            TextButton.icon(
              onPressed: () => notif.markAllRead(),
              icon: const Icon(Icons.done_all, size: 18),
              label: const Text('Mark all read'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (notif.error != null)
            ErrorBanner(
              message: notif.error!,
              onRetry: () { notif.clearError(); notif.loadFeed(); },
              onDismiss: () => notif.clearError(),
            ),
          Expanded(
            child: notif.loading
                ? const Center(child: CircularProgressIndicator())
                : notif.feedTasks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.notifications_none, size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text('No notifications yet', style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey.shade600)),
                        const SizedBox(height: 4),
                        Text('Comments on your tasks will appear here', style: TextStyle(color: Colors.grey.shade500)),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => notif.loadFeed(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                    itemCount: notif.feedTasks.length,
                    itemBuilder: (_, i) {
                      final task = notif.feedTasks[i];
                      final commentCount = task.comments.length;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ExpansionTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.chat_outlined, size: 18, color: theme.colorScheme.primary),
                          ),
                          title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Row(
                            children: [
                              Text(task.projectName ?? 'Unknown project', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                              if (commentCount > 0) ...[
                                const SizedBox(width: 8),
                                Icon(Icons.comment_outlined, size: 12, color: Colors.grey.shade400),
                                const SizedBox(width: 2),
                                Text('$commentCount', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                              ],
                            ],
                          ),
                          children: task.comments.isEmpty
                              ? [Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text('No comments', style: TextStyle(color: Colors.grey.shade400)),
                                )]
                              : task.comments.reversed.map((c) => Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                                        child: Text(c.userName[0].toUpperCase(),
                                          style: TextStyle(fontSize: 10, color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(children: [
                                              Text(c.userName, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                                              const Spacer(),
                                              if (c.createdAt != null)
                                                Text(c.createdAt!.substring(0, 10), style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                                            ]),
                                            const SizedBox(height: 2),
                                            Text(c.content, style: const TextStyle(fontSize: 13)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )).toList(),
                        ),
                      );
                    },
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
