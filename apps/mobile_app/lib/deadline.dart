// A future with a deadline whose timer a screen can cancel.
//
// `Future.timeout` keeps its timer private. A State that is disposed while the
// future is still running therefore cannot cancel it, and on the phone that is
// harmless because the future finishes and the timer goes with it. In a widget
// test the future is a real file read, and a real read never finishes inside
// the fake clock - so the timer is still armed when the test ends, and the
// binding reports "A Timer is still pending even after the widget tree was
// disposed" for a timer the test never started.
//
// Twenty tests failed that way: the projects list, the assistant's online
// section, and the charts room, each of them arming a deadline in initState.
// This is the same deadline, with a handle the State can cancel in dispose().

import 'dart:async';

class Deadline<T> {
  Deadline(Future<T> future, Duration limit) {
    _timer = Timer(limit, () {
      if (_settled) return;
      _settled = true;
      _completer.completeError(
        TimeoutException('gave up after $limit', limit),
      );
    });
    future.then(
      (value) {
        if (_settled) return;
        _settled = true;
        _timer.cancel();
        _completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (_settled) return;
        _settled = true;
        _timer.cancel();
        _completer.completeError(error, stack);
      },
    );
  }

  final Completer<T> _completer = Completer<T>();
  late final Timer _timer;
  bool _settled = false;

  Future<T> get future => _completer.future;

  /// The waiting widget is gone: drop the timer. The future it was waiting on
  /// never completes, which is what a disposed screen wants.
  void cancel() {
    if (_settled) return;
    _settled = true;
    _timer.cancel();
  }
}
