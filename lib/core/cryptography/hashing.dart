import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

Future<String> copyWithSha256(Stream<List<int>> source, File target) async {
  final digestSink = _DigestSink();
  final hasher = sha256.startChunkedConversion(digestSink);
  final out = target.openWrite();
  try {
    await for (final chunk in source) {
      hasher.add(chunk);
      out.add(chunk);
    }
  } finally {
    await out.close();
  }
  hasher.close();
  return digestSink.value.toString();
}

Future<String> sha256OfFile(File file) async {
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString();
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
