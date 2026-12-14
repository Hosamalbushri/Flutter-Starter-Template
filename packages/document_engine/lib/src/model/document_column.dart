import 'package:meta/meta.dart';

import '../numerics/decimal_number.dart';
import 'document_value.dart';

/// Textual and visual alignment for table columns.
enum ColumnAlignment {
  start,
  center,
  end,
}

/// A validation function for a document cell value.
/// Returns an error message if invalid, or `null` if valid.
typedef ColumnValidator = String? Function(DocumentValue value);

/// Definition of a single tabular column in a document.
@immutable
class DocumentColumn {
  const DocumentColumn({
    required this.id,
    required this.label,
    required this.type,
    this.alignment = ColumnAlignment.start,
    this.formatPattern,
    this.isRequired = false,
    this.isHidden = false,
    this.width,
    this.validator,
    this.description,
    this.isUnique = false,
    this.defaultValue,
    this.exampleValue,
    this.isImportable = true,
    this.supportedAliases = const [],
    this.groupLabel,
  });

  /// Factory for text column.
  factory DocumentColumn.text({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.start,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
    String? groupLabel,
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.text,
    alignment: alignment,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
    groupLabel: groupLabel,
  );

  /// Factory for integer column.
  factory DocumentColumn.integer({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.end,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
    String? groupLabel,
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.integer,
    alignment: alignment,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
    groupLabel: groupLabel,
  );

  /// Factory for decimal column.
  factory DocumentColumn.decimal({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.end,
    String? formatPattern,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.decimal,
    alignment: alignment,
    formatPattern: formatPattern,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
  );

  /// Factory for date column.
  factory DocumentColumn.date({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.center,
    String? formatPattern,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.date,
    alignment: alignment,
    formatPattern: formatPattern,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
  );

  /// Factory for dateTime column.
  factory DocumentColumn.dateTime({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.center,
    String? formatPattern,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.dateTime,
    alignment: alignment,
    formatPattern: formatPattern,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
  );

  /// Factory for boolean column.
  factory DocumentColumn.boolean({
    required String id,
    required String label,
    ColumnAlignment alignment = ColumnAlignment.center,
    bool isRequired = false,
    bool isHidden = false,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool isUnique = false,
    Object? defaultValue,
    String? exampleValue,
    bool isImportable = true,
    List<String> supportedAliases = const [],
  }) => DocumentColumn(
    id: id,
    label: label,
    type: ColumnType.boolean,
    alignment: alignment,
    isRequired: isRequired,
    isHidden: isHidden,
    width: width,
    validator: validator,
    description: description,
    isUnique: isUnique,
    defaultValue: defaultValue,
    exampleValue: exampleValue,
    isImportable: isImportable,
    supportedAliases: supportedAliases,
  );

  final String id;
  final String label;
  final ColumnType type;
  final ColumnAlignment alignment;
  final String? formatPattern;
  final bool isRequired;
  final bool isHidden;
  final double? width;
  final ColumnValidator? validator;

  /// Optional human-readable explanation of this column for import guidance.
  final String? description;

  /// Whether values in this column must be unique across the dataset.
  final bool isUnique;

  /// Optional fallback default value when cell is missing or empty.
  final Object? defaultValue;

  /// Concrete sample value for documentation and CSV templates.
  final String? exampleValue;

  /// Whether this column can be imported from external files.
  final bool isImportable;

  /// Supported alias names (e.g. Arabic and English synonyms) for automatic header mapping.
  final List<String> supportedAliases;

  /// Optional super-header label used to group adjacent columns under a
  /// shared parent header (e.g. `الكمية الدفترية` -> `رئيسي | فرعي | تحليلي`).
  final String? groupLabel;

  /// Coerces a raw value into a [DocumentValue] adhering to this column's type.
  DocumentValue parseValue(Object? raw) {
    if (raw == null) {
      return NullDocumentValue(type);
    }
    if (raw is DocumentValue) {
      if (raw.type == type || raw.isNull) {
        return raw;
      }
      return parseValue(raw.raw);
    }

    final rawStr = raw.toString().trim();
    if (rawStr.isEmpty) {
      return NullDocumentValue(type);
    }

    switch (type) {
      case ColumnType.text:
        return TextDocumentValue(rawStr);
      case ColumnType.integer:
        if (raw is int) return IntDocumentValue(raw);
        final parsed = int.tryParse(rawStr);
        if (parsed != null) return IntDocumentValue(parsed);
        // Fallback: double to int
        final d = double.tryParse(rawStr);
        if (d != null) return IntDocumentValue(d.toInt());
        throw FormatException(
          'Cannot parse "$rawStr" as integer for column "$id"',
        );
      case ColumnType.decimal:
        if (raw is DecimalNumber) return DecimalDocumentValue(raw);
        if (raw is int) return DecimalDocumentValue(DecimalNumber.fromInt(raw));
        if (raw is double) {
          return DecimalDocumentValue(DecimalNumber.fromDouble(raw));
        }
        final dec = DecimalNumber.tryParse(rawStr);
        if (dec != null) return DecimalDocumentValue(dec);
        throw FormatException(
          'Cannot parse "$rawStr" as decimal for column "$id"',
        );
      case ColumnType.date:
        if (raw is DateTime) return DateDocumentValue(raw);
        final dt = DateTime.tryParse(rawStr);
        if (dt != null) return DateDocumentValue(dt);
        throw FormatException(
          'Cannot parse "$rawStr" as date for column "$id"',
        );
      case ColumnType.dateTime:
        if (raw is DateTime) return DateTimeDocumentValue(raw);
        final dt = DateTime.tryParse(rawStr);
        if (dt != null) return DateTimeDocumentValue(dt);
        throw FormatException(
          'Cannot parse "$rawStr" as dateTime for column "$id"',
        );
      case ColumnType.boolean:
        if (raw is bool) return BoolDocumentValue(value: raw);
        final lower = rawStr.toLowerCase();
        if (lower == 'true' ||
            lower == '1' ||
            lower == 'yes' ||
            lower == 'y' ||
            lower == 'نعم') {
          return const BoolDocumentValue(value: true);
        }
        if (lower == 'false' ||
            lower == '0' ||
            lower == 'no' ||
            lower == 'n' ||
            lower == 'لا') {
          return const BoolDocumentValue(value: false);
        }
        throw FormatException(
          'Cannot parse "$rawStr" as boolean for column "$id"',
        );
    }
  }

  /// Copies this column definition with modified fields.
  DocumentColumn copyWith({
    String? id,
    String? label,
    ColumnType? type,
    ColumnAlignment? alignment,
    String? formatPattern,
    bool? isRequired,
    bool? isHidden,
    double? width,
    ColumnValidator? validator,
    String? description,
    bool? isUnique,
    Object? defaultValue,
    String? exampleValue,
    bool? isImportable,
    List<String>? supportedAliases,
  }) => DocumentColumn(
    id: id ?? this.id,
    label: label ?? this.label,
    type: type ?? this.type,
    alignment: alignment ?? this.alignment,
    formatPattern: formatPattern ?? this.formatPattern,
    isRequired: isRequired ?? this.isRequired,
    isHidden: isHidden ?? this.isHidden,
    width: width ?? this.width,
    validator: validator ?? this.validator,
    description: description ?? this.description,
    isUnique: isUnique ?? this.isUnique,
    defaultValue: defaultValue ?? this.defaultValue,
    exampleValue: exampleValue ?? this.exampleValue,
    isImportable: isImportable ?? this.isImportable,
    supportedAliases: supportedAliases ?? this.supportedAliases,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DocumentColumn &&
          other.id == id &&
          other.label == label &&
          other.type == type &&
          other.alignment == alignment &&
          other.formatPattern == formatPattern &&
          other.isRequired == isRequired &&
          other.isHidden == isHidden &&
          other.width == width &&
          other.description == description &&
          other.isUnique == isUnique &&
          other.isImportable == isImportable);

  @override
  int get hashCode => Object.hash(
    id,
    label,
    type,
    alignment,
    formatPattern,
    isRequired,
    isHidden,
    width,
    description,
    isUnique,
    isImportable,
  );

  @override
  String toString() => 'DocumentColumn(id: $id, label: $label, type: $type)';
}
