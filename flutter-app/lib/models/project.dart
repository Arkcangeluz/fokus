class Project {
  final String id;
  final String name;
  final String? description;
  final String? key;
  final DateTime? createdAt;
  final List<Participant>? participants;

  Project({
    required this.id,
    required this.name,
    this.description,
    this.key,
    this.createdAt,
    this.participants,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      key: json['key'],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      participants: (json['participants'] as List<dynamic>?)
          ?.map((p) => Participant.fromJson(p))
          .toList(),
    );
  }
}

class Participant {
  final String userId;
  final String userName;
  final String role;

  Participant({
    required this.userId,
    required this.userName,
    this.role = 'member',
  });

  factory Participant.fromJson(Map<String, dynamic> json) {
    return Participant(
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? '',
      role: json['role'] ?? 'member',
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'user_name': userName,
        'role': role,
      };
}
