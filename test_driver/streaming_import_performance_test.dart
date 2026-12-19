import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Strict result exporter for the Phase 08-D device benchmark.
///
/// Run with:
/// `flutter drive --driver=test_driver/streaming_import_performance_test.dart
///  --target=integration_test/streaming_import_performance_test.dart ...`
Future<void> main() async {
  final driverStartedAt = DateTime.now().toUtc();

  await integrationDriver(
    responseDataCallback: (data) async {
      if (data == null) {
        throw StateError('Driver received no integration response data.');
      }
      stdout.writeln('INTEGRATION_RESPONSE_KEYS=${data.keys.toList()}');
      final report = data['phase_08_d_streaming_certification'];
      if (report is! Map<String, dynamic>) {
        throw StateError(
          'Missing phase_08_d_streaming_certification; refusing to treat '
          'the existing Phase 08-C artifact as current results. '
          'Received keys: ${data.keys.toList()}',
        );
      }
      final runId = report['runId'];
      final generatedAtMs = report['generatedAtEpochMs'];
      if (report['schemaVersion'] != 1 ||
          report['resultContract'] != 'phase-08-d-streaming-v1' ||
          runId is! String ||
          !RegExp(r'^08d-[0-9]+-[0-9a-f]+$').hasMatch(runId) ||
          generatedAtMs is! int) {
        throw StateError('Phase 08-D result contract is invalid.');
      }
      // Device and host clocks can differ slightly. This rejects stale output
      // while allowing a bounded 60 second clock skew.
      if (generatedAtMs <
          driverStartedAt.millisecondsSinceEpoch -
              const Duration(seconds: 60).inMilliseconds) {
        throw StateError(
          'Phase 08-D report timestamp predates this driver run.',
        );
      }
      for (final key in const [
        'streamingWorkerQuiescent',
        'streamingWorkerActive',
        'legacyQuiescent',
        'legacyActive',
      ]) {
        final group = report[key];
        if (group is! Map<String, dynamic> ||
            group['sampleCount'] != 5 ||
            group['runs'] is! List ||
            (group['runs'] as List).length != 5) {
          throw StateError('Expected five $key samples in current report.');
        }
      }

      final evidenceDir = Directory('build/performance_evidence/phase_08_d');
      await evidenceDir.create(recursive: true);
      final exportData = Map<String, dynamic>.of(data)
        ..['_phase08D_export'] = {
          'driverStartedAtUtc': driverStartedAt.toIso8601String(),
          'receivedAtUtc': DateTime.now().toUtc().toIso8601String(),
          'validatedRunId': runId,
        };
      final encoded = const JsonEncoder.withIndent('  ').convert(exportData);
      final uniqueFile = File('${evidenceDir.path}/$runId.json');
      if (uniqueFile.existsSync()) {
        throw StateError(
          'Run ID collision: $runId already has an evidence file.',
        );
      }
      await _writeVerified(uniqueFile, encoded);
      // Maintain the standard Flutter response filename as a convenience, but
      // only after validating and atomically exporting this run's unique file.
      await _writeVerified(
        File('build/integration_response_data.json'),
        encoded,
      );
      stdout.writeln('PHASE_08_D_EVIDENCE=${uniqueFile.path}');
      stdout.writeln('PHASE_08_D_RUN_ID=$runId');
    },
  );
}

Future<void> _writeVerified(File destination, String contents) async {
  await destination.parent.create(recursive: true);
  final temporary = File('${destination.path}.tmp');
  await temporary.writeAsString(contents, flush: true);
  await temporary.rename(destination.path);
  final decoded = jsonDecode(await destination.readAsString());
  if (decoded is! Map<String, dynamic> ||
      decoded['phase_08_d_streaming_certification'] == null) {
    throw StateError('Export verification failed for ${destination.path}.');
  }
}
