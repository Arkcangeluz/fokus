class Task {
  final String id;
  final String title;
  final String? description;
  final String priority;
  final String serviceClass;
  final String? assignedTo;
  final String? assignedToName;
  final String? createdByName;
  final String status;
  final String? columnId;
  final bool isCompleted;
  final bool archived;
  final List<String> labels;
  final List<ActivityEvent> activityLog;
  final List<Follower> followers;
  final List<Comment> comments;
  final List<ChecklistItem> checklist;
  final List<Attachment> attachments;
  final String? dueDate;
  final String? todoStartedAt;
  final String? inProgressStartedAt;
  final String? doneAt;
  final String projectId;
  final String workspaceId;
  final double position;

  Task({
    required this.id,
    required this.title,
    this.description,
    this.priority = 'medium',
    this.serviceClass = 'standard',
    this.assignedTo,
    this.assignedToName,
    this.createdByName,
    this.status = 'backlog',
    this.columnId,
    this.isCompleted = false,
    this.archived = false,
    this.labels = const [],
    this.activityLog = const [],
    this.followers = const [],
    this.comments = const [],
    this.checklist = const [],
    this.attachments = const [],
    this.dueDate,
    this.todoStartedAt,
    this.inProgressStartedAt,
    this.doneAt,
    this.projectId = '',
    this.workspaceId = '',
    this.position = 0,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['_id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'],
      priority: json['priority'] ?? 'medium',
      serviceClass: json['service_class'] ?? 'standard',
      assignedTo: json['assigned_to'],
      assignedToName: json['assigned_to_name'],
      createdByName: json['created_by_name'],
      status: json['status'] ?? 'backlog',
      columnId: json['column_id'],
      isCompleted: json['is_completed'] ?? false,
      archived: json['archived'] ?? false,
      labels: (json['labels'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      activityLog: (json['activity_log'] as List<dynamic>?)
              ?.map((e) => ActivityEvent.fromJson(e))
              .toList() ??
          [],
      followers: (json['followers'] as List<dynamic>?)
              ?.map((e) => Follower.fromJson(e))
              .toList() ??
          [],
      comments: (json['comments'] as List<dynamic>?)
              ?.map((e) => Comment.fromJson(e))
              .toList() ??
          [],
      checklist: (json['checklist'] as List<dynamic>?)
              ?.map((e) => ChecklistItem.fromJson(e))
              .toList() ??
          [],
      attachments: (json['attachments'] as List<dynamic>?)
              ?.map((e) => Attachment.fromJson(e))
              .toList() ??
          [],
      dueDate: json['due_date'],
      todoStartedAt: json['todo_started_at'],
      inProgressStartedAt: json['in_progress_started_at'],
      doneAt: json['done_at'],
      projectId: json['project_id'] ?? '',
      workspaceId: json['workspace_id'] ?? '',
      position: (json['position'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        if (description != null) 'description': description,
        'priority': priority,
        'service_class': serviceClass,
        if (assignedTo != null) 'assigned_to': assignedTo,
        if (assignedToName != null) 'assigned_to_name': assignedToName,
        if (columnId != null) 'column_id': columnId,
        if (dueDate != null) 'due_date': dueDate,
        'archived': archived,
      };
}

class ActivityEvent {
  final String userId;
  final String userName;
  final String action;
  final String? fromColumn;
  final String? toColumn;
  final String? detail;
  final String? timestamp;

  ActivityEvent({
    required this.userId,
    required this.userName,
    required this.action,
    this.fromColumn,
    this.toColumn,
    this.detail,
    this.timestamp,
  });

  factory ActivityEvent.fromJson(Map<String, dynamic> json) {
    return ActivityEvent(
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? '',
      action: json['action'] ?? '',
      fromColumn: json['from_column'],
      toColumn: json['to_column'],
      detail: json['detail'],
      timestamp: json['timestamp'],
    );
  }
}

class Follower {
  final String userId;
  final String userName;

  Follower({required this.userId, required this.userName});

  factory Follower.fromJson(Map<String, dynamic> json) {
    return Follower(
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'user_name': userName,
      };
}

class Comment {
  final String id;
  final String userId;
  final String userName;
  final String content;
  final String? createdAt;

  Comment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.content,
    this.createdAt,
  });

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? '',
      content: json['content'] ?? '',
      createdAt: json['created_at'],
    );
  }
}

class ChecklistItem {
  final String id;
  final String text;
  final bool checked;

  ChecklistItem({
    required this.id,
    required this.text,
    this.checked = false,
  });

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id'] ?? '',
      text: json['text'] ?? '',
      checked: json['checked'] ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'checked': checked,
      };
}

class Attachment {
  final String id;
  final String filename;
  final String url;
  final String uploadedBy;
  final String uploadedByName;
  final String? uploadedAt;

  Attachment({
    required this.id,
    required this.filename,
    required this.url,
    required this.uploadedBy,
    this.uploadedByName = '',
    this.uploadedAt,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      id: json['id'] ?? '',
      filename: json['filename'] ?? '',
      url: json['url'] ?? '',
      uploadedBy: json['uploaded_by'] ?? '',
      uploadedByName: json['uploaded_by_name'] ?? '',
      uploadedAt: json['uploaded_at'],
    );
  }
}
