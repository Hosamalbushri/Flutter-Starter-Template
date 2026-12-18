import 'dart:io';
import 'dart:typed_data';

/// Compresses [input] with raw DEFLATE using native `dart:io` `zlib`.
Uint8List rawDeflateBytes(List<int> input) {
  final codec = ZLibCodec(raw: true, level: ZLibOption.defaultLevel);
  final compressed = codec.encode(input);
  return compressed is Uint8List ? compressed : Uint8List.fromList(compressed);
}
