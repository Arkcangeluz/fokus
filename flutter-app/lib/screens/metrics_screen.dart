import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../providers/project_provider.dart';
import '../widgets/error_banner.dart';

class MetricsScreen extends StatefulWidget {
  final String workspaceId;
  const MetricsScreen({super.key, required this.workspaceId});
  @override
  State<MetricsScreen> createState() => _MetricsScreenState();
}

class _MetricsScreenState extends State<MetricsScreen> {
  String? _selectedProjectId;
  Map<String, dynamic>? _cfdData;
  Map<String, dynamic>? _cycleData;
  Map<String, dynamic>? _throughputData;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final projects = context.read<ProjectProvider>().projects;
      if (projects.isNotEmpty && mounted) _loadMetrics(projects.first.id);
    });
  }

  Future<void> _loadMetrics(String pid) async {
    setState(() {
      _selectedProjectId = pid;
      _loading = true;
      _error = null;
    });
    final api = ApiService();
    try {
      final results = await Future.wait([
        api.get('/api/v1/workspaces/${widget.workspaceId}/metrics/cfd', params: {'project_id': pid}),
        api.get('/api/v1/workspaces/${widget.workspaceId}/metrics/cycle-time', params: {'project_id': pid, 'limit': '50'}),
        api.get('/api/v1/workspaces/${widget.workspaceId}/metrics/throughput', params: {'project_id': pid}),
      ]);
      if (mounted) setState(() {
        _cfdData = results[0];
        _cycleData = results[1];
        _throughputData = results[2];
      });
    } catch (e) {
      if (mounted) setState(() {
        _error = e is ApiException ? e.message : 'Failed to load metrics';
      });
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectProvider>().projects;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Metrics')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                value: _selectedProjectId,
                decoration: const InputDecoration(labelText: 'Project', prefixIcon: Icon(Icons.folder_outlined)),
                items: projects.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                onChanged: (v) { if (v != null) _loadMetrics(v); },
              ),
            ),
            const SizedBox(height: 20),
            if (_error != null)
              ErrorBanner(
                message: _error!,
                onRetry: () { if (_selectedProjectId != null) _loadMetrics(_selectedProjectId!); setState(() => _error = null); },
                onDismiss: () => setState(() => _error = null),
              ),
            if (_selectedProjectId == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(Icons.bar_chart_outlined, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('Select a project', style: TextStyle(color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              )
            else ...[
              _metricCard(
                title: 'Cumulative Flow Diagram',
                icon: Icons.area_chart,
                color: theme.colorScheme.primary,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _cfdData != null
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.show_chart, size: 48, color: theme.colorScheme.primary.withOpacity(0.3)),
                                const SizedBox(height: 8),
                                Text('CFD: ${_cfdData?['columns']?.join(', ') ?? ''}', style: TextStyle(color: Colors.grey.shade500), textAlign: TextAlign.center),
                              ],
                            ),
                          )
                        : const SizedBox(),
              ),
              const SizedBox(height: 12),
              _metricCard(
                title: 'Cycle Time (avg ${_cycleData?['average_hours'] ?? 0}h)',
                icon: Icons.timeline,
                color: Colors.teal,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _cycleData != null
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.timeline, size: 48, color: Colors.teal.withOpacity(0.3)),
                                const SizedBox(height: 8),
                                Text('${(_cycleData?['tasks'] as List?)?.length ?? 0} completed tasks',
                                  style: TextStyle(color: Colors.grey.shade500)),
                              ],
                            ),
                          )
                        : const SizedBox(),
              ),
              const SizedBox(height: 12),
              _metricCard(
                title: 'Throughput',
                icon: Icons.trending_up,
                color: Colors.orange,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _throughputData != null
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.trending_up, size: 48, color: Colors.orange.withOpacity(0.3)),
                                const SizedBox(height: 8),
                                Text('${(_throughputData?['data'] as List?)?.length ?? 0} weeks of data',
                                  style: TextStyle(color: Colors.grey.shade500)),
                              ],
                            ),
                          )
                        : const SizedBox(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metricCard({required String title, required IconData icon, required Color color, required Widget child}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            ]),
            const SizedBox(height: 12),
            SizedBox(height: 200, child: child),
          ],
        ),
      ),
    );
  }
}
