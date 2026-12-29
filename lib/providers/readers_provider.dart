import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/reader.dart';
import '../services/link_service.dart';

/// The other readers, and who follows whom, for as long as an account is
/// signed in.
class ReadersProvider extends ChangeNotifier {
  ReadersProvider(this._links);

  final LinkService _links;
  final _subscriptions = <StreamSubscription<Object?>>[];
  String? _uid;
  List<Reader>? _all;
  Map<String, FollowState>? _following;
  Map<String, FollowState>? _followers;

  /// False until everything is known once: until then nobody can be said to
  /// be missing.
  bool get isLoaded => _all != null && _following != null && _followers != null;

  /// One's own profile, or null until it is known.
  Reader? get me => _all?.where((r) => r.uid == _uid).firstOrNull;

  /// The others: those one follows first, then by name.
  List<Reader> get others {
    int rank(Reader r) => followState(r) == FollowState.following ? 0 : 1;
    return [...?_all?.where((r) => r.uid != _uid)]..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
      });
  }

  FollowState followState(Reader reader) => _following?[reader.uid] ?? FollowState.none;

  bool canSee(Reader reader) => !reader.isPrivate || followState(reader) == FollowState.following;

  /// Those who would like to see one's library.
  List<Reader> get requests => _whoFollow(FollowState.asked);
  List<Reader> get followers => _whoFollow(FollowState.following);

  List<Reader> _whoFollow(FollowState state) => [for (final r in others) if (_followers?[r.uid] == state) r];

  void watch(String uid) {
    if (_uid == uid) return;
    stop();
    _uid = uid;
    _listen(_links.watchReaders(), (all) => _all = all, const <Reader>[]);
    const nobody = <String, FollowState>{};
    _listen(_links.watchFollowing(uid), (follows) => _following = follows, nobody);
    _listen(_links.watchFollowers(uid), (follows) => _followers = follows, nobody);
  }

  /// Without permission there is [nothing] to show, rather than a page that
  /// loads for ever.
  void _listen<T>(Stream<T> stream, void Function(T value) keep, T nothing) {
    _subscriptions.add(stream.listen(
      (value) {
        keep(value);
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Readers stream error: $e');
        keep(nothing);
        notifyListeners();
      },
    ));
  }

  /// Called on sign-out.
  void stop([String? uid]) {
    // A newer session may already be watching.
    if (uid != null && uid != _uid) return;
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _uid = null;
    _all = null;
    _following = null;
    _followers = null;
  }

  // The streams answer at once with what was just written, even offline.

  Future<void> follow(Reader reader) => _links.follow(from: _uid!, to: reader);
  Future<void> unfollow(Reader reader) => _links.unfollow(from: _uid!, to: reader.uid);
  Future<void> accept(Reader reader) => _links.accept(from: reader.uid, to: _uid!);

  /// Turns a request down, or takes back what was accepted.
  Future<void> remove(Reader reader) => _links.unfollow(from: reader.uid, to: _uid!);

  Future<void> setPrivate(bool private) =>
      _links.setPrivate(uid: _uid!, private: private, waiting: [for (final r in requests) r.uid]);

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }
}
