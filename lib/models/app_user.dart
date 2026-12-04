/// Represents a registered EventNest user profile stored at `/users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.attendedCount,
    this.createdAt,
  });

  final String uid;
  final String name;
  final String email;
  final int attendedCount;
  final DateTime? createdAt;

  /// Returns `"Unknown user"` when [name] is empty or missing.
  String get displayName => name.trim().isEmpty ? 'Unknown user' : name.trim();
}
