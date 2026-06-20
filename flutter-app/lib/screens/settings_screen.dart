import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  final String workspaceId;
  const SettingsScreen({super.key, required this.workspaceId});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _avatarUploading = false;

  Future<void> _uploadAvatar() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.path == null) return;
    setState(() => _avatarUploading = true);
    try {
      final api = ApiService();
      await api.uploadFile('/api/v1/auth/avatar', file.path!, file.name);
      if (mounted) {
        await context.read<AuthProvider>().init();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avatar updated')));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to upload avatar')));
    }
    if (mounted) setState(() => _avatarUploading = false);
  }

  Future<void> _deleteAvatar() async {
    setState(() => _avatarUploading = true);
    try {
      final api = ApiService();
      await api.delete('/api/v1/auth/avatar');
      if (mounted) {
        await context.read<AuthProvider>().init();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avatar removed')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to remove avatar')));
    }
    if (mounted) setState(() => _avatarUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.person_outlined, color: Colors.teal),
                    ),
                    const SizedBox(width: 12),
                    const Text('Profile', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  ]),
                  const Divider(height: 24),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _uploadAvatar,
                        child: Stack(
                          children: [
                            _buildAvatar(auth.user),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: _avatarUploading
                                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(auth.user?.fullName ?? auth.user?.email ?? 'User',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                            const SizedBox(height: 2),
                            Text(auth.user?.email ?? '', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                SizedBox(
                                  height: 32,
                                  child: OutlinedButton.icon(
                                    onPressed: _uploadAvatar,
                                    icon: const Icon(Icons.camera_alt, size: 14),
                                    label: const Text('Upload', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
                                  ),
                                ),
                                if (auth.user?.avatarUrl != null && auth.user!.avatarUrl!.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 32,
                                    child: OutlinedButton.icon(
                                      onPressed: _deleteAvatar,
                                      icon: const Icon(Icons.delete_outline, size: 14),
                                      label: const Text('Remove', style: TextStyle(fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red,
                                        side: const BorderSide(color: Colors.red),
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: theme.colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: Icon(Icons.dns_outlined, color: theme.colorScheme.primary),
                    ),
                    const SizedBox(width: 12),
                    const Text('Server Configuration', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  ]),
                  const Divider(height: 24),
                  _infoRow(Icons.link, 'Host', ApiConfig.host),
                  const SizedBox(height: 12),
                  _infoRow(Icons.numbers, 'Port', ApiConfig.port),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.email_outlined, color: Colors.teal),
                    ),
                    const SizedBox(width: 12),
                    const Text('Account', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  ]),
                  const Divider(height: 24),
                  _infoRow(Icons.email_outlined, 'Email', auth.user?.email ?? 'Not logged in'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                auth.logout();
                Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
              },
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: BorderSide(color: Colors.red.shade200),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(User? user) {
    final theme = Theme.of(context);
    if (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          '${ApiConfig.baseUrl}${user.avatarUrl}',
          width: 64, height: 64,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 64, height: 64,
            decoration: BoxDecoration(color: theme.colorScheme.primary.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(Icons.person, size: 28, color: theme.colorScheme.primary.withOpacity(0.5)),
          ),
          loadingBuilder: (_, child, progress) {
            if (progress == null) return child;
            return Container(
              width: 64, height: 64,
              decoration: BoxDecoration(color: theme.colorScheme.primary.withOpacity(0.1), shape: BoxShape.circle),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2, value: progress.expectedTotalBytes != null ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes! : null)),
            );
          },
        ),
      );
    }
    return CircleAvatar(
      radius: 32,
      backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
      child: Icon(Icons.person, size: 28, color: theme.colorScheme.primary.withOpacity(0.5)),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 8),
        Text('$label: ', style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
      ],
    );
  }
}
