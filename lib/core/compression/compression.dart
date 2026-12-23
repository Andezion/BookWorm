import 'dart:io';
import 'dart:typed_data';

abstract interface class CompressionCodec {
  String get id;
  Uint8List compress(Uint8List data);
  Uint8List decompress(Uint8List data);
}

class GzipCodec implements CompressionCodec {
  const GzipCodec({this.level = 6});

  final int level;

  @override
  String get id => 'gzip';

  @override
  Uint8List compress(Uint8List data) => Uint8List.fromList(GZipCodec(level: level).encode(data));

  @override
  Uint8List decompress(Uint8List data) => Uint8List.fromList(GZipCodec().decode(data));
}

bool isAlreadyCompressed(Uint8List data) {
  if (data.length < 4) return false;
  final jpeg = data[0] == 0xFF && data[1] == 0xD8;
  final png = data[0] == 0x89 && data[1] == 0x50 && data[2] == 0x4E && data[3] == 0x47;
  final gif = data[0] == 0x47 && data[1] == 0x49 && data[2] == 0x46;
  final webp = data.length > 12 && data[8] == 0x57 && data[9] == 0x45 && data[10] == 0x42 && data[11] == 0x50;
  return jpeg || png || gif || webp;
}
