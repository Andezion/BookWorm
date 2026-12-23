import 'dart:convert';
import 'dart:typed_data';

String decodeText(Uint8List bytes, {String? declaredEncoding}) {
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), littleEndian: false);
  }
  final enc = declaredEncoding?.toLowerCase();
  if (enc == 'windows-1251' || enc == 'cp1251') return decodeCp1251(bytes);
  if (enc == 'iso-8859-1' || enc == 'latin1') return latin1.decode(bytes);
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return decodeCp1251(bytes);
  }
}

String? xmlDeclaredEncoding(Uint8List bytes) {
  final head = String.fromCharCodes(bytes.take(200).where((b) => b < 128));
  return RegExp(r'''encoding=["']([\w-]+)["']''').firstMatch(head)?.group(1);
}

String _utf16(Uint8List bytes, {required bool littleEndian}) {
  final data = ByteData.sublistView(bytes);
  final units = <int>[
    for (var i = 0; i + 1 < bytes.length; i += 2)
      data.getUint16(i, littleEndian ? Endian.little : Endian.big),
  ];
  return String.fromCharCodes(units);
}

String decodeCp1251(Uint8List bytes) {
  final buffer = StringBuffer();
  for (final b in bytes) {
    if (b < 0x80) {
      buffer.writeCharCode(b);
    } else if (b >= 0xC0) {
      buffer.writeCharCode(0x0410 + (b - 0xC0)); 
    } else {
      buffer.writeCharCode(_cp1251High[b - 0x80]);
    }
  }
  return buffer.toString();
}

const _cp1251High = <int>[
  0x0402, 0x0403, 0x201A, 0x0453, 0x201E, 0x2026, 0x2020, 0x2021, 
  0x20AC, 0x2030, 0x0409, 0x2039, 0x040A, 0x040C, 0x040B, 0x040F,
  0x0452, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0xFFFD, 0x2122, 0x0459, 0x203A, 0x045A, 0x045C, 0x045B, 0x045F,
  0x00A0, 0x040E, 0x045E, 0x0408, 0x00A4, 0x0490, 0x00A6, 0x00A7,
  0x0401, 0x00A9, 0x0404, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x0407,
  0x00B0, 0x00B1, 0x0406, 0x0456, 0x0491, 0x00B5, 0x00B6, 0x00B7,
  0x0451, 0x2116, 0x0454, 0x00BB, 0x0458, 0x0405, 0x0455, 0x0457,
];

String collapseWhitespace(String s) => s.replaceAll(RegExp(r'\s+'), ' ');
