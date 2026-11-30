import 'streaming_import_models.dart';
import 'streaming_import_staging.dart';

class FileStreamingImportSource implements StreamingImportSource {
  const FileStreamingImportSource(this.path, {this.chunkSize = 64 * 1024});
  final String path;
  final int chunkSize;
  @override
  int? get byteLength => null;
  @override
  String get filePath => path;
  @override
  Stream<List<int>> openRead() =>
      Stream<List<int>>.error(UnsupportedError('File streaming unavailable.'));
}

class FileStreamingImportStagingStore implements StreamingImportStagingStore {
  static Future<FileStreamingImportStagingStore> create() =>
      Future.error(UnsupportedError('File staging unavailable.'));
  String get stagingPath => '';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FileStreamingDuplicateTracker implements StreamingDuplicateTracker {
  static Future<FileStreamingDuplicateTracker> create() =>
      Future.error(UnsupportedError('File duplicate tracking unavailable.'));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
