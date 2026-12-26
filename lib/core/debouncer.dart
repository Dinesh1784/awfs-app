import 'dart:async';

/// Waits [delay] after the last call before running; skips repeats of the same text.
/// Used for every search box so typing doesn't fire one API call per key.
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 500)});
  final Duration delay;
  Timer? _timer;
  String? _last;

  void run(String text, void Function(String text) action) {
    final t = text.trim();
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (t == _last) return;
      _last = t;
      action(t);
    });
  }

  void dispose() => _timer?.cancel();
}

/// For autocomplete pickers: waits for typing to pause, then searches.
/// Older calls resolve to null (their results are dropped), so only the newest search returns data.
class DebouncedSearch<T> {
  DebouncedSearch(
    this.search, {
    this.delay = const Duration(milliseconds: 500),
    this.minLength = 2,
  });
  final Future<List<T>> Function(String q) search;
  final Duration delay;
  final int minLength;
  int _seq = 0;
  String? _lastQuery;
  List<T> _lastResult = const [];

  Future<List<T>> call(String raw) async {
    final q = raw.trim();
    final seq = ++_seq;
    if (q.length < minLength) return const [];
    if (q == _lastQuery) return _lastResult;
    await Future<void>.delayed(delay);
    if (seq != _seq) {
      return const []; // user kept typing; a newer call will answer
    }
    try {
      final r = await search(q);
      if (seq != _seq) return const [];
      _lastQuery = q;
      _lastResult = r;
      return r;
    } catch (_) {
      return const [];
    }
  }
}
