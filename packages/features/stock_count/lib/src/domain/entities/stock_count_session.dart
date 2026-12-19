import 'package:flutter/foundation.dart';

/// Lifecycle status of a physical stock count session.
enum StockCountStatus {
  draft(0),
  inProgress(1),
  completed(2);

  const StockCountStatus(this.code);

  final int code;

  static StockCountStatus fromCode(int code) {
    return StockCountStatus.values.firstWhere(
      (s) => s.code == code,
      orElse: () => StockCountStatus.draft,
    );
  }
}

/// Pure domain entity representing an inventory stocktaking session.
@immutable
class StockCountSession {
  const StockCountSession({
    required this.id,
    required this.title,
    required this.warehouseName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
    this.totalItems = 0,
    this.countedItems = 0,
    this.matchedItems = 0,
    this.surplusItems = 0,
    this.shortageItems = 0,
    this.discrepancyItems = 0,
    this.zeroExpectedItems = 0,
    this.negativeExpectedItems = 0,
    this.isBlindCount = false,
    this.lockPinHash,
  });

  final String id;
  final String title;
  final String warehouseName;
  final StockCountStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;
  final int totalItems;
  final int countedItems;
  final int matchedItems;
  final int surplusItems;
  final int shortageItems;
  final int discrepancyItems;
  final int zeroExpectedItems;
  final int negativeExpectedItems;
  final bool isBlindCount;
  final String? lockPinHash;

  int get positiveExpectedItems =>
      (totalItems - zeroExpectedItems - negativeExpectedItems).clamp(
        0,
        totalItems,
      );

  /// Total items visible in the primary list/KPIs. Blind sessions created
  /// from a blind package have expected=0 on all items, so they must count
  /// [totalItems] rather than [positiveExpectedItems].
  int get visibleTotalItems =>
      isBlindCount ? totalItems : positiveExpectedItems;

  bool get isCompleted => status == StockCountStatus.completed;

  StockCountSession copyWith({
    String? id,
    String? title,
    String? warehouseName,
    StockCountStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? completedAt,
    int? totalItems,
    int? countedItems,
    int? matchedItems,
    int? surplusItems,
    int? shortageItems,
    int? discrepancyItems,
    int? zeroExpectedItems,
    int? negativeExpectedItems,
    bool? isBlindCount,
    String? lockPinHash,
  }) {
    return StockCountSession(
      id: id ?? this.id,
      title: title ?? this.title,
      warehouseName: warehouseName ?? this.warehouseName,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
      totalItems: totalItems ?? this.totalItems,
      countedItems: countedItems ?? this.countedItems,
      matchedItems: matchedItems ?? this.matchedItems,
      surplusItems: surplusItems ?? this.surplusItems,
      shortageItems: shortageItems ?? this.shortageItems,
      discrepancyItems: discrepancyItems ?? this.discrepancyItems,
      zeroExpectedItems: zeroExpectedItems ?? this.zeroExpectedItems,
      negativeExpectedItems:
          negativeExpectedItems ?? this.negativeExpectedItems,
      isBlindCount: isBlindCount ?? this.isBlindCount,
      lockPinHash: lockPinHash ?? this.lockPinHash,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockCountSession &&
        other.id == id &&
        other.title == title &&
        other.warehouseName == warehouseName &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.completedAt == completedAt &&
        other.totalItems == totalItems &&
        other.countedItems == countedItems &&
        other.matchedItems == matchedItems &&
        other.surplusItems == surplusItems &&
        other.shortageItems == shortageItems &&
        other.discrepancyItems == discrepancyItems &&
        other.zeroExpectedItems == zeroExpectedItems &&
        other.negativeExpectedItems == negativeExpectedItems &&
        other.isBlindCount == isBlindCount &&
        other.lockPinHash == lockPinHash;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    warehouseName,
    status,
    createdAt,
    updatedAt,
    completedAt,
    totalItems,
    countedItems,
    matchedItems,
    surplusItems,
    shortageItems,
    discrepancyItems,
    zeroExpectedItems,
    negativeExpectedItems,
    isBlindCount,
    lockPinHash,
  );
}

/// Input payload for creating a new stock count session.
@immutable
class CreateStockSessionInput {
  const CreateStockSessionInput({
    required this.title,
    required this.warehouseName,
    this.isBlindCount = false,
    this.lockPinHash,
  });

  final String title;
  final String warehouseName;
  final bool isBlindCount;
  final String? lockPinHash;
}
