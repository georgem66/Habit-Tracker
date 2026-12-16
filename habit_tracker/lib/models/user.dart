class UserModel {
  final String id;
  final String email;
  final String displayName;
  final int points;
  final bool isPremium;
  final int maxHabits;

  const UserModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.points = 0,
    this.isPremium = false,
    this.maxHabits = 3,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      id: (data['id'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      displayName: (data['displayName'] as String?) ?? 'User',
      points: (data['points'] as num?)?.toInt() ?? 0,
      isPremium: data['isPremium'] == true,
      maxHabits: (data['maxHabits'] as num?)?.toInt() ?? 3,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'displayName': displayName,
      'points': points,
      'isPremium': isPremium,
      'maxHabits': maxHabits,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? displayName,
    int? points,
    bool? isPremium,
    int? maxHabits,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      points: points ?? this.points,
      isPremium: isPremium ?? this.isPremium,
      maxHabits: maxHabits ?? this.maxHabits,
    );
  }
}
