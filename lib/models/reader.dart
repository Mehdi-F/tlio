/// Somebody who uses the app.
class Reader {
  final String uid;

  /// Null when the account has none.
  final String? name;
  final String? photoUrl;

  /// Whether they choose who sees their library.
  final bool isPrivate;

  const Reader({required this.uid, this.name, this.photoUrl, this.isPrivate = false});

  factory Reader.fromMap(String uid, Map<String, dynamic> map) {
    final name = (map['displayName'] as String?)?.trim();
    return Reader(
      uid: uid,
      name: name == null || name.isEmpty ? null : name,
      photoUrl: map['photoUrl'] as String?,
      isPrivate: map['private'] == true,
    );
  }
}

/// Where somebody stands in following somebody else.
enum FollowState {
  none,

  /// Asked, and waiting for an answer.
  asked,
  following,
}
