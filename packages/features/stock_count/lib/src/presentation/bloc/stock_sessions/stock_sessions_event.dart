import 'dart:async';

import 'package:rev_sync/rev_sync.dart';

enum StockSessionsFilter { all, active, completed }

enum StockSessionsSort {
  recentFirst,
  titleAsc,
  progressDesc,
  discrepanciesDesc,
}

sealed class StockSessionsEvent {
  const StockSessionsEvent();
}

final class StockSessionsLoadRequested extends StockSessionsEvent {
  const StockSessionsLoadRequested({this.completer});

  final Completer<void>? completer;
}

final class StockSessionsSearchChanged extends StockSessionsEvent {
  const StockSessionsSearchChanged(this.query);

  final String query;
}

final class StockSessionsFilterChanged extends StockSessionsEvent {
  const StockSessionsFilterChanged(this.filter);

  final StockSessionsFilter filter;
}

final class StockSessionsSortChanged extends StockSessionsEvent {
  const StockSessionsSortChanged(this.sort);

  final StockSessionsSort sort;
}

final class StockSessionsResetFilters extends StockSessionsEvent {
  const StockSessionsResetFilters();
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

final class StockSessionDeleteUndone extends StockSessionsEvent {
  const StockSessionDeleteUndone();
}

final class StockSessionDeleteCommitted extends StockSessionsEvent {
  const StockSessionDeleteCommitted(this.sessionId);

  final String sessionId;
}

final class StockSessionSelectionToggled extends StockSessionsEvent {
  const StockSessionSelectionToggled(this.sessionId);

  final String sessionId;
}

final class StockSessionSelectionCleared extends StockSessionsEvent {
  const StockSessionSelectionCleared();
}

final class StockSessionsMerged extends StockSessionsEvent {
  const StockSessionsMerged({
    required this.title,
    required this.warehouseName,
  });

  final String title;
  final String warehouseName;
}

final class StockSessionsSyncRequested extends StockSessionsEvent {
  const StockSessionsSyncRequested();
}

final class StockSessionsSyncStatusUpdated extends StockSessionsEvent {
  const StockSessionsSyncStatusUpdated(this.status);

  final SyncStatus status;
}
