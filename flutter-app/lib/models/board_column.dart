class BoardColumn {
  final String id;
  final String name;
  final String category;
  final int position;
  final int? wipLimit;
  final String? projectId;
  final String? entryCriteria;
  final String? exitCriteria;
  final bool isBacklog;
  final String color;
  final int itemCount;

  BoardColumn({
    required this.id,
    required this.name,
    this.category = 'todo',
    this.position = 0,
    this.wipLimit,
    this.projectId,
    this.entryCriteria,
    this.exitCriteria,
    this.isBacklog = false,
    this.color = '#6B7280',
    this.itemCount = 0,
  });

  factory BoardColumn.fromJson(Map<String, dynamic> json) {
    return BoardColumn(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      category: json['category'] ?? 'todo',
      position: json['position'] ?? 0,
      wipLimit: json['wip_limit'],
      projectId: json['project_id'],
      entryCriteria: json['entry_criteria'],
      exitCriteria: json['exit_criteria'],
      isBacklog: json['is_backlog'] ?? false,
      color: json['color'] ?? '#6B7280',
      itemCount: json['item_count'] ?? 0,
    );
  }
}
