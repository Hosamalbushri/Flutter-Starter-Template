import 'dart:typed_data';

Future<String> saveBytesToFile(
  Uint8List bytes, {
  required String directoryPath,
  required String fileName,
}) => throw UnsupportedError('Saving files by path is not supported on Web.');
