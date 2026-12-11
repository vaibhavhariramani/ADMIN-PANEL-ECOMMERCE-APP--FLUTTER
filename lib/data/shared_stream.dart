import 'dart:async';

/// One live subscription shared by every screen. A new listener gets the last
/// value at once, so screens open filled instead of loading again.
class SharedStream<T> {
  SharedStream(this._source) {
    _all.add(this);
  }

  static final _all = <SharedStream<Object?>>[];

  /// Drops everything cached, for when the signed-in user changes.
  static void resetAll() {
    for (final s in _all) {
      s.reset();
    }
  }

  final Stream<T> Function() _source;
  final _listeners = <MultiStreamController<T>>{};
  StreamSubscription<T>? _subscription;
  T? last;

  late final Stream<T> stream = Stream<T>.multi((listener) {
    _listeners.add(listener);
    final value = last;
    if (value != null) listener.add(value);
    _subscription ??= _source().listen(
      (v) {
        last = v;
        for (final l in _listeners.toList()) {
          l.add(v);
        }
      },
      onError: (Object e, StackTrace s) {
        final waiting = _listeners.toList();
        // So that "Try again" subscribes afresh.
        reset();
        for (final l in waiting) {
          l.addError(e, s);
        }
      },
    );
    listener.onCancel = () => _listeners.remove(listener);
  }, isBroadcast: true);

  void reset() {
    _subscription?.cancel();
    _subscription = null;
    last = null;
  }
}
