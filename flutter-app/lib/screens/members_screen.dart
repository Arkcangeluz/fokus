import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/member_provider.dart';
import '../providers/workspace_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/error_banner.dart';

class MembersScreen extends StatefulWidget {
  final String workspaceId;
  const MembersScreen({super.key, required this.workspaceId});
  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _emailCtrl = TextEditingController();
  String _inviteRole = 'member';

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'owner': return Colors.amber;
      case 'admin': return Colors.purple;
      case 'member': return Colors.blue;
      case 'viewer': return Colors.grey;
      default: return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = context.watch<MemberProvider>().members;
    final wsProv = context.watch<WorkspaceProvider>();
    final auth = context.watch<AuthProvider>();
    final isOwner = wsProv.currentWorkspace?.ownerId == auth.user?.id;
    final theme = Theme.of(context);

    return Scaffold(
      body: Column(
        children: [
          if (context.watch<MemberProvider>().error != null)
            ErrorBanner(
              message: context.watch<MemberProvider>().error!,
              onRetry: () { context.read<MemberProvider>().clearError(); context.read<MemberProvider>().loadMembers(widget.workspaceId); },
              onDismiss: () => context.read<MemberProvider>().clearError(),
            ),
          if (isOwner)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.person_add_outlined, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('Invite Member', style: TextStyle(fontWeight: FontWeight.w600, color: theme.colorScheme.primary)),
                      ]),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _emailCtrl,
                              decoration: const InputDecoration(labelText: 'Email', isDense: true, prefixIcon: Icon(Icons.email_outlined, size: 18)),
                              keyboardType: TextInputType.emailAddress,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 110,
                            child: DropdownButtonFormField<String>(
                              value: _inviteRole,
                              decoration: const InputDecoration(isDense: true, labelText: 'Role', contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                              items: ['member', 'admin', 'viewer'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                              onChanged: (v) => setState(() => _inviteRole = v ?? 'member'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final email = _emailCtrl.text.trim();
                            if (email.isEmpty) return;
                            final ok = await context.read<MemberProvider>().invite(widget.workspaceId, email, _inviteRole);
                            if (ok && context.mounted) {
                              _emailCtrl.clear();
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invitation sent')));
                            } else if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to invite member')));
                            }
                          },
                          icon: const Icon(Icons.send, size: 16),
                          label: const Text('Send Invite'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: members.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outlined, size: 64, color: Colors.grey.shade300),
                          const SizedBox(height: 12),
                          Text('No members', style: TextStyle(color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => context.read<MemberProvider>().loadMembers(widget.workspaceId),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                      itemCount: members.length,
                      itemBuilder: (_, i) {
                        final m = members[i];
                        final color = _roleColor(m.role);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: color.withOpacity(0.15),
                                  child: Text(
                                    (m.fullName ?? m.email)[0].toUpperCase(),
                                    style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.fullName ?? m.email, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                                      if (m.fullName != null)
                                        Text(m.email, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    m.role == 'owner' ? 'Owner' : m.role == 'admin' ? 'Admin' : m.role == 'viewer' ? 'Viewer' : 'Member',
                                    style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500),
                                  ),
                                ),
                                if (isOwner && m.role != 'owner') ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: Icon(Icons.remove_circle_outline, color: Colors.red.shade300, size: 20),
                                    onPressed: () async {
                                      final ok = await context.read<MemberProvider>().remove(widget.workspaceId, m.userId);
                                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                        content: Text(ok ? 'Member removed' : context.read<MemberProvider>().error ?? 'Failed to remove member'),
                                        backgroundColor: ok ? null : Colors.red.shade400,
                                      ));
                                    },
                                  ),
                                ],
                              ],
                            ),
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
