sealed class StockSessionsEvent {
  const StockSessionsEvent();
}

final class StockSessionsLoadRequested extends StockSessionsEvent {
  const StockSessionsLoadRequested();
}

final class StockSessionCreated extends StockSessionsEvent {
  const StockSessionCreated({
    required this.title,
    required this.warehouseName,
  });

  final String title;
  final String warehouseName;
}

final class StockSessionDeleted extends StockSessionsEvent {
  const StockSessionDeleted(this.sessionId);

  final String sessionId;
}

final class StockSessionsSyncRequested extends StockSessionsEvent {
  const StockSessionsSyncRequested();
}
