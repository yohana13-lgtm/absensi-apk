/// User model.
class User {
  final int id;
  final String employeeId;
  final String name;
  final String email;
  final bool isEnrolled;

  User({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.email,
    required this.isEnrolled,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      employeeId: json['employeeId'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      isEnrolled: json['isEnrolled'] ?? false,
    );
  }
}
