import 'package:objectbox/objectbox.dart';

/// ObjectBox row for an extracted wallet counterparty or service account.
///
/// Includes materialized summary fields (`transactionCount`, `totalVolume`,
/// `lastTransactionAt`, `displayNameNormalized`) so searching, filtering,
/// sorting, and pagination execute natively in ObjectBox without loading all
/// child transactions into memory.
@Entity()
class WalletAccountEntity {
  WalletAccountEntity({
    this.id = 0,
    required this.accountKey,
    required this.kindName,
    required this.normalizedId,
    required this.displayName,
    this.displayNameNormalized = '',
    this.provider,
    this.observedNamesJson = '[]',
    this.transactionCount = 0,
    this.totalVolume = 0,
    required this.lastTransactionAt,
    required this.updatedAt,
  });

  @Id()
  int id;

  /// Canonical account key (e.g. `subscriber:775670062`).
  @Unique()
  String accountKey;

  @Index()
  String kindName;

  @Index()
  String normalizedId;

  String displayName;

  /// Arabic-normalized display name for fast case-insensitive `contains` search.
  @Index()
  String displayNameNormalized;

  String? provider;
  String observedNamesJson;

  /// Materialized number of persisted transactions for this account.
  int transactionCount;

  /// Materialized sum of `debit + credit` for descending volume sort.
  double totalVolume;

  @Property(type: PropertyType.dateNanoUtc)
  @Index()
  DateTime lastTransactionAt;

  @Property(type: PropertyType.dateNanoUtc)
  DateTime updatedAt;
}
