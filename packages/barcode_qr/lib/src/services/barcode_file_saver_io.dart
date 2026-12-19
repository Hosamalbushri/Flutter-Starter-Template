import 'dart:io';
import 'dart:typed_data';

Future<String> saveBytesToFile(
  Uint8List bytes, {
  required String directoryPath,
  required String fileName,
}) async {
  final file = File('$directoryPath/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
