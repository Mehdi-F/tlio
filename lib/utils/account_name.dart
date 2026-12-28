import 'package:firebase_auth/firebase_auth.dart' show User;

/// The name of an account, or null if it has none.
///
/// Signed in with the phone's own Google window, the name may only be on the
/// Google side of the account, not on Firebase's.
String? accountName(User? user) => [user?.displayName, ...?user?.providerData.map((p) => p.displayName)]
    .nonNulls
    .map((name) => name.trim())
    .where((name) => name.isNotEmpty)
    .firstOrNull;
