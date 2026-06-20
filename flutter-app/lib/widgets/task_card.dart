import 'package:flutter/material.dart';
import '../models/task.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final String columnColor;
  final VoidCallback onTap;
  final bool isDragging;

  const TaskCard({
    super.key,
    required this.task,
    required this.columnColor,
    required this.onTap,
    this.isDragging = false,
  });

  Color _priorityColor() {
    switch (task.priority) {
      case 'low': return Colors.grey;
      case 'medium': return Colors.blue;
      case 'high': return Colors.orange;
      case 'critical': return Colors.red;
      default: return Colors.blue;
    }
  }

  Color _parseColor(String hex) {
    hex = hex.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final priorityColor = _priorityColor();
    final colColor = _parseColor(columnColor);

    return Opacity(
      opacity: isDragging ? 0.4 : 1.0,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 2),
        elevation: isDragging ? 0 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: colColor, width: 3)),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(color: priorityColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text(task.priority == 'low' ? 'Low' : task.priority == 'medium' ? 'Med' : task.priority == 'high' ? 'High' : 'Crit',
                      style: TextStyle(fontSize: 10, color: priorityColor, fontWeight: FontWeight.w500)),
                    const Spacer(),
                    if (task.serviceClass != 'standard')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: task.serviceClass == 'expedite' ? Colors.red.shade50 : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          task.serviceClass == 'expedite' ? 'Expedite' : 'Fixed',
                          style: TextStyle(fontSize: 9, color: task.serviceClass == 'expedite' ? Colors.red : Colors.amber.shade800),
                        ),
                      ),
                    if (task.archived) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.archive, size: 12, color: Colors.grey.shade400),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(task.title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, height: 1.3), maxLines: 2, overflow: TextOverflow.ellipsis),
                if (task.labels.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    children: task.labels.map((l) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: Colors.purple.shade50, borderRadius: BorderRadius.circular(4)),
                      child: Text(l, style: TextStyle(fontSize: 9, color: Colors.purple.shade400)),
                    )).toList(),
                  ),
                ],
                if (task.assignedToName != null || task.checklist.isNotEmpty || task.comments.isNotEmpty || task.attachments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        if (task.assignedToName != null) ...[
                          Icon(Icons.person, size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 2),
                          Flexible(child: Text(task.assignedToName!, style: TextStyle(fontSize: 10, color: Colors.grey.shade500), overflow: TextOverflow.ellipsis)),
                        ],
                        const Spacer(),
                        if (task.checklist.isNotEmpty) ...[
                          Icon(Icons.checklist, size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 2),
                          Text('${task.checklist.where((c) => c.checked).length}/${task.checklist.length}', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ],
                        if (task.comments.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.comment_outlined, size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 2),
                          Text('${task.comments.length}', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
