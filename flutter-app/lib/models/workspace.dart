class Workspace {
  final String id;
  final String name;
  final String? description;
  final String ownerId;
  final List<Member> members;
  final DateTime? createdAt;

  Workspace({
    required this.id,
    required this.name,
    this.description,
    required this.ownerId,
    this.members = const [],
    this.createdAt,
  });

  factory Workspace.fromJson(Map<String, dynamic> json) {
    return Workspace(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      ownerId: json['owner_id'] ?? '',
      members: (json['members'] as List<dynamic>?)
              ?.map((m) => Member.fromJson(m))
              .toList() ??
          [],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
    );
  }
}

class Member {
  final String userId;
  final String email;
  final String? fullName;
  final String role;
  final DateTime? joinedAt;

  Member({
    required this.userId,
    required this.email,
    this.fullName,
    required this.role,
    this.joinedAt,
  });

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(
      userId: json['user_id'] ?? '',
      email: json['email'] ?? '',
      fullName: json['full_name'],
      role: json['role'] ?? 'member',
      joinedAt: json['joined_at'] != null
          ? DateTime.tryParse(json['joined_at'])
          : null,
    );
  }
}

class CreateWorkspaceRequest {
  final String name;
  final String? description;

  CreateWorkspaceRequest({required this.name, this.description});

  Map<String, dynamic> toJson() =>
      {'name': name, if (description != null) 'description': description};
}
