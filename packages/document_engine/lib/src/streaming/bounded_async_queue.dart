import 'dart:async';
import 'dart:collection';

/// FIFO queue whose producer waits whenever [capacity] items are outstanding.
class BoundedAsyncQueue<T> {
  BoundedAsyncQueue(this.capacity) {
    if (capacity <= 0) {
      throw ArgumentError.value(capacity, 'capacity', 'Must be positive.');
    }
  }

  final int capacity;
  final Queue<T> _items = Queue<T>();
  final Queue<Completer<void>> _spaceWaiters = Queue<Completer<void>>();
  final Queue<Completer<T?>> _itemWaiters = Queue<Completer<T?>>();
  bool _closed = false;
  Object? _error;
  StackTrace? _errorStack;
  int maxDepth = 0;

  int get length => _items.length;
  bool get isClosed => _closed;

  Future<void> add(T item) async {
    if (_closed) throw StateError('Cannot add to a closed queue.');
    while (_items.length >= capacity && !_closed) {
      final waiter = Completer<void>();
      _spaceWaiters.add(waiter);
      await waiter.future;
    }
    if (_closed) throw StateError('Cannot add to a closed queue.');

    if (_itemWaiters.isNotEmpty) {
      _itemWaiters.removeFirst().complete(item);
      return;
    }
    _items.addLast(item);
    if (_items.length > maxDepth) maxDepth = _items.length;
  }

  Future<T?> take() async {
    if (_items.isNotEmpty) {
      final item = _items.removeFirst();
      _releaseProducer();
      return item;
    }
    if (_closed) return _finishTake();

    final waiter = Completer<T?>();
    _itemWaiters.add(waiter);
    return waiter.future;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    while (_spaceWaiters.isNotEmpty) {
      _spaceWaiters.removeFirst().complete();
    }
    if (_items.isEmpty) _completeConsumers();
  }

  void closeWithError(Object error, StackTrace stackTrace) {
    _error = error;
    _errorStack = stackTrace;
    close();
  }

  T? _finishTake() {
    final error = _error;
    if (error != null) Error.throwWithStackTrace(error, _errorStack!);
    return null;
  }

  void _releaseProducer() {
    if (_spaceWaiters.isNotEmpty) _spaceWaiters.removeFirst().complete();
    if (_closed && _items.isEmpty) _completeConsumers();
  }

  void _completeConsumers() {
    while (_itemWaiters.isNotEmpty) {
      final waiter = _itemWaiters.removeFirst();
      final error = _error;
      if (error == null) {
        waiter.complete(null);
      } else {
        waiter.completeError(error, _errorStack);
      }
    }
  }
}
