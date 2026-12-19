import 'dart:async';

import '../model/document_row.dart';
import '../model/document_value.dart';
import 'streaming_import_models.dart';

/// Disk- or database-backed staging used between non-overlapping phases.
abstract interface class StreamingImportStagingStore {
  Future<void> initialize();
  Future<void> addParsed(RawImportRow row);
  Future<void> finishParsed();
  Stream<RawImportRow> readParsed();
  Future<void> addValidated(DocumentRow row);
  Future<void> finishValidated();
  Stream<DocumentRow> readValidated();
  Future<void> cleanup();
}

/// Duplicate index. Production streaming runs should use a disk/database
/// implementation rather than retaining every key in a Dart [Set].
abstract interface class StreamingDuplicateTracker {
  bool contains(String namespace, String value);
  void add(String namespace, String value);
  FutureOr<void> close();
}

/// Produces the feature-specific canonical value used for duplicate checks.
typedef StreamingDuplicateKeyNormalizer =
    String Function(String columnId, DocumentValue value);
