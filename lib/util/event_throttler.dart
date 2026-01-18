import 'dart:async';

/// Throttles events to reduce UI update frequency and prevent frame drops
class EventThrottler<T> {
  final Duration interval;
  final void Function(T event) onThrottledEvent;

  Timer? _timer;
  T? _latestEvent;
  bool _isWaiting = false;

  EventThrottler({
    required this.interval,
    required this.onThrottledEvent,
  });

  void processEvent(T event) {
    _latestEvent = event;

    if (!_isWaiting) {
      _isWaiting = true;
      onThrottledEvent(event);

      _timer = Timer(interval, () {
        _isWaiting = false;
        if (_latestEvent != null) {
          onThrottledEvent(_latestEvent as T);
        }
      });
    }
  }

  void dispose() {
    _timer?.cancel();
  }
}
