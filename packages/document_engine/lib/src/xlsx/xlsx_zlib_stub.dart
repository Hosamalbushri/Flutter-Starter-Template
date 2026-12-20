import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Web fallback for raw DEFLATE compression using `package:archive`.
Uint8List rawDeflateBytes(List<int> input) {
  final compressed = Deflate(input).getBytes();
  return Uint8List.fromList(compressed);
}
