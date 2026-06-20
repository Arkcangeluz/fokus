class User {
  final String id;
  final String email;
  final String? fullName;
  final int mana;
  final String? avatarUrl;

  User({required this.id, required this.email, this.fullName, this.mana = 0, this.avatarUrl});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['_id'] ?? '',
      email: json['email'] ?? '',
      fullName: json['full_name'],
      mana: json['mana'] ?? 0,
      avatarUrl: json['avatar_url'],
    );
  }
}
