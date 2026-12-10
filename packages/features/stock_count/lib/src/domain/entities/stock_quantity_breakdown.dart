import 'package:flutter/foundation.dart';

/// Packaging level targeted during rapid counting or barcode scanning.
enum StockCountUnitLevel { main, sub, analytical }

/// Represents a 3-tier packaging quantity:
/// [main] (e.g. cartons), [sub] (e.g. packs), and [analytical] (e.g. pieces).
@immutable
class StockQuantityBreakdown {
  const StockQuantityBreakdown({
    this.main = 0,
    this.sub = 0,
    this.analytical = 0,
  });

  /// Reconstructs a signed 3-tier breakdown from [total] smallest units.
  factory StockQuantityBreakdown.fromTotalSmallestUnits(
    int total, {
    required int subFactor,
    required int analyticalFactor,
  }) {
    if (total == 0) return const StockQuantityBreakdown();
    final sf = subFactor < 1 ? 1 : subFactor;
    final af = analyticalFactor < 1 ? 1 : analyticalFactor;
    final sign = total < 0 ? -1 : 1;
    final absTotal = total.abs();
    final perMain = sf * af;

    final main = absTotal ~/ perMain;
    final remAfterMain = absTotal % perMain;
    final sub = remAfterMain ~/ af;
    final analytical = remAfterMain % af;

    return StockQuantityBreakdown(
      main: main * sign,
      sub: sub * sign,
      analytical: analytical * sign,
    );
  }

  final int main;
  final int sub;
  final int analytical;

  bool get isZero => main == 0 && sub == 0 && analytical == 0;

  /// Normalizes [analytical] -> [sub] -> [main] using [subFactor] (sub per main)
  /// and [analyticalFactor] (analytical per sub).
  StockQuantityBreakdown normalize({
    required int subFactor,
    required int analyticalFactor,
  }) {
    final sf = subFactor < 1 ? 1 : subFactor;
    final af = analyticalFactor < 1 ? 1 : analyticalFactor;

    var nextMain = main;
    var nextSub = sub;
    var nextAnalytical = analytical;

    if (af > 1 && nextAnalytical >= af) {
      nextSub += nextAnalytical ~/ af;
      nextAnalytical = nextAnalytical % af;
    }
    if (sf > 1 && nextSub >= sf) {
      nextMain += nextSub ~/ sf;
      nextSub = nextSub % sf;
    }

    return StockQuantityBreakdown(
      main: nextMain,
      sub: nextSub,
      analytical: nextAnalytical,
    );
  }

  /// Converts the 3-tier quantity into total smallest (analytical) units.
  int toTotalSmallestUnits({
    required int subFactor,
    required int analyticalFactor,
  }) {
    final sf = subFactor < 1 ? 1 : subFactor;
    final af = analyticalFactor < 1 ? 1 : analyticalFactor;
    return (main * sf * af) + (sub * af) + analytical;
  }

  /// Equivalent decimal quantity expressed in main units.
  double toMainEquivalent({
    required int subFactor,
    required int analyticalFactor,
  }) {
    final sf = subFactor < 1 ? 1 : subFactor;
    final af = analyticalFactor < 1 ? 1 : analyticalFactor;
    final divisor = sf * af;
    return toTotalSmallestUnits(subFactor: sf, analyticalFactor: af) / divisor;
  }

  String formatCompact() => '$main / $sub / $analytical';

  /// Adds [delta] to [level] and normalizes across packaging tiers.
  StockQuantityBreakdown addToLevel(
    int delta,
    StockCountUnitLevel level, {
    required int subFactor,
    required int analyticalFactor,
  }) {
    final nextMain = level == StockCountUnitLevel.main ? main + delta : main;
    final nextSub = level == StockCountUnitLevel.sub ? sub + delta : sub;
    final nextAnalytical = level == StockCountUnitLevel.analytical
        ? analytical + delta
        : analytical;
    return StockQuantityBreakdown(
      main: nextMain < 0 ? 0 : nextMain,
      sub: nextSub < 0 ? 0 : nextSub,
      analytical: nextAnalytical < 0 ? 0 : nextAnalytical,
    ).normalize(subFactor: subFactor, analyticalFactor: analyticalFactor);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockQuantityBreakdown &&
        other.main == main &&
        other.sub == sub &&
        other.analytical == analytical;
  }

  @override
  int get hashCode => Object.hash(main, sub, analytical);
}
