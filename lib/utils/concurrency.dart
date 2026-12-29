import 'dart:async';
import 'dart:collection';

/// Runs `action` over `items` with at most `concurrency` operations in flight at once.
Future<void> forEachBounded<T>(
  List<T> items,
  int concurrency,
  Future<void> Function(T item) action,
) async {
  var index = 0;

  Future<void> worker() async {
    while (true) {
      final current = index;
      if (current >= items.length) return;
      index++;
      await action(items[current]);
    }
  }

  await Future.wait(List.generate(concurrency, (_) => worker()));
}

/// Lets at most [places] jobs through at once; the others wait their turn.
class Turnstile {
  Turnstile(this.places);

  final int places;
  final _waiting = Queue<Completer<void>>();
  int _inside = 0;

  Future<T> run<T>(Future<T> Function() job) async {
    if (_inside >= places) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future; // whoever leaves gives their place
    } else {
      _inside++;
    }
    try {
      return await job();
    } finally {
      _waiting.isEmpty ? _inside-- : _waiting.removeFirst().complete();
    }
  }
}
