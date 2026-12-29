import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/reader.dart';

/// What readers know of each other: profiles, and who follows whom.
///
/// Who may see what is enforced by the Firestore rules
/// (firestore.rules.example); the app only shows it.
class LinkService {
  final FirebaseFirestore _firestore;

  LinkService({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) => _firestore.collection('users').doc(uid);

  /// One document per pair, named after both so that the rules can look it up.
  DocumentReference<Map<String, dynamic>> _followDoc(String from, String to) =>
      _firestore.collection('follows').doc('${from}_$to');

  Future<void> ensureProfile({required String uid, String? displayName, String? photoUrl}) {
    return _userDoc(uid).set({
      'displayName': ?displayName,
      'photoUrl': ?photoUrl,
      // Written by earlier versions. Other readers have no use for it.
      'email': FieldValue.delete(),
    }, SetOptions(merge: true));
  }

  /// Yearly reading goals, keyed by year (2026 → 24). Kept on the profile
  /// doc rather than in local prefs so the goal follows the user between the
  /// APK and the web build. Years without a goal are simply absent.
  Stream<Map<int, int>> watchReadingGoals(String uid) {
    return _userDoc(uid).snapshots().map((snapshot) {
      final raw = snapshot.data()?['readingGoals'] as Map<String, dynamic>? ?? const {};
      final goals = <int, int>{};
      for (final entry in raw.entries) {
        final year = int.tryParse(entry.key);
        final value = entry.value;
        if (year != null && value is num) goals[year] = value.toInt();
      }
      return goals;
    });
  }

  /// Sets [year]'s goal, or clears it when [goal] is null.
  Future<void> setReadingGoal({required String uid, required int year, int? goal}) {
    return _userDoc(uid).set({
      'readingGoals': {'$year': goal ?? FieldValue.delete()},
    }, SetOptions(merge: true));
  }

  /// Everybody who has opened the app, oneself included.
  Stream<List<Reader>> watchReaders() => _firestore
      .collection('users')
      .snapshots()
      .map((snapshot) => [for (final doc in snapshot.docs) Reader.fromMap(doc.id, doc.data())]);

  /// Those [uid] follows or has asked to follow.
  Stream<Map<String, FollowState>> watchFollowing(String uid) => _watchFollows(mine: 'from', theirs: 'to', uid: uid);

  /// Those who follow [uid] or have asked to.
  Stream<Map<String, FollowState>> watchFollowers(String uid) => _watchFollows(mine: 'to', theirs: 'from', uid: uid);

  Stream<Map<String, FollowState>> _watchFollows({required String mine, required String theirs, required String uid}) =>
      _firestore.collection('follows').where(mine, isEqualTo: uid).snapshots().map((snapshot) => {
            for (final doc in snapshot.docs)
              doc.data()[theirs] as String:
                  doc.data()['accepted'] == true ? FollowState.following : FollowState.asked,
          });

  /// Follows a public profile, or asks a private one.
  Future<void> follow({required String from, required Reader to}) => _followDoc(from, to.uid).set({
        'from': from,
        'to': to.uid,
        'accepted': !to.isPrivate,
        'at': FieldValue.serverTimestamp(),
      });

  Future<void> accept({required String from, required String to}) =>
      _followDoc(from, to).update({'accepted': true});

  /// Stops following, withdraws a request, turns one down or removes a
  /// follower: in each case nothing is left.
  Future<void> unfollow({required String from, required String to}) => _followDoc(from, to).delete();

  /// [waiting] are those whose request has had no answer. Nobody has to ask a
  /// public profile, so opening it accepts them.
  Future<void> setPrivate({required String uid, required bool private, Iterable<String> waiting = const []}) {
    final batch = _firestore.batch()..set(_userDoc(uid), {'private': private}, SetOptions(merge: true));
    if (!private) {
      for (final from in waiting) {
        batch.update(_followDoc(from, uid), {'accepted': true});
      }
    }
    return batch.commit();
  }
}
