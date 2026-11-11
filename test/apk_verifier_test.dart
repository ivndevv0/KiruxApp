import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/services/system/apk_verifier.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('kirux_apk_verifier_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> writeApk(List<int> bytes, [String fileName = 'kirux_test.apk']) async {
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  test('un APK íntegro y firmado pasa la verificación', () async {
    final path = await writeApk(_buildZip(_sampleEntries()));
    final result = await ApkVerifier.verifyFile(path);

    expect(result.isValid, isTrue, reason: result.message);
    expect(result.verifiedEntries, _sampleEntries().length);
    expect(result.totalEntries, _sampleEntries().length);
    expect(result.sha256, isNotNull);
  });

  test('detecta datos comprimidos dañados (causa de "el paquete no es válido")', () async {
    final entries = _sampleEntries();
    final bytes = _buildZip(entries);
    _corruptEntryData(bytes, 'lib/arm64-v8a/libapp.so');

    final result = await ApkVerifier.verifyFile(await writeApk(bytes));

    expect(result.isValid, isFalse);
    expect(result.failedEntry, 'lib/arm64-v8a/libapp.so');
    expect(result.message, contains('dañados'));
  });

  test('detecta tamaños inconsistentes entre cabecera local e índice central', () async {
    final entries = _sampleEntries()
        .map((e) => e.name == 'lib/arm64-v8a/libapp.so' ? e.copyWith(forcedLocalCsizeOffset: 495) : e)
        .toList();

    final result = await ApkVerifier.verifyFile(await writeApk(_buildZip(entries)));

    expect(result.isValid, isFalse);
    expect(result.failedEntry, 'lib/arm64-v8a/libapp.so');
    expect(result.message, contains('inconsistentes'));
  });

  test('detecta un APK truncado', () async {
    final bytes = _buildZip(_sampleEntries());
    final truncated = bytes.sublist(0, bytes.length - 300);

    final result = await ApkVerifier.verifyFile(await writeApk(truncated, 'truncado.apk'));

    expect(result.isValid, isFalse);
    expect(result.message, contains('truncado'));
  });

  test('rechaza un archivo que no es ZIP', () async {
    final garbage = Uint8List(600 * 1024);
    for (var i = 0; i < garbage.length; i++) {
      garbage[i] = i % 251;
    }

    final result = await ApkVerifier.verifyFile(await writeApk(garbage, 'no_es_apk.apk'));

    expect(result.isValid, isFalse);
    expect(result.message, contains('cabecera ZIP ausente'));
  });

  test('rechaza un SHA-256 esperado distinto', () async {
    final path = await writeApk(_buildZip(_sampleEntries()));
    final result = await ApkVerifier.verifyFile(path, expectedSha256: 'a' * 64);

    expect(result.isValid, isFalse);
    expect(result.message, contains('SHA-256'));
  });

  test('rechaza un tamaño esperado distinto', () async {
    final bytes = _buildZip(_sampleEntries());
    final path = await writeApk(bytes);
    final result = await ApkVerifier.verifyFile(path, expectedSize: bytes.length + 1);

    expect(result.isValid, isFalse);
    expect(result.message, contains('descarga corrupta o incompleta'));
  });

  test('rechaza un APK sin firma cuando es obligatoria', () async {
    final unsigned = _sampleEntries().where((e) => !e.name.startsWith('META-INF/')).toList();
    final result = await ApkVerifier.verifyFile(await writeApk(_buildZip(unsigned), 'sin_firma.apk'));

    expect(result.isValid, isFalse);
    expect(result.message, contains('no está firmado'));
  });

  test('acepta la firma v1 presente en META-INF', () async {
    final path = await writeApk(_buildZip(_sampleEntries()));
    final result = await ApkVerifier.verifyFile(path);

    expect(result.isValid, isTrue);
    expect(result.message, contains('firmado'));
  });
}

class _ZipEntry {
  const _ZipEntry(this.name, this.data, {this.forcedLocalCsizeOffset});

  final String name;
  final List<int> data;

  /// Simula APKs reconstruidos a mano: la cabecera local declara un tamaño
  /// distinto al del índice central.
  final int? forcedLocalCsizeOffset;

  _ZipEntry copyWith({int? forcedLocalCsizeOffset}) => _ZipEntry(
        name,
        data,
        forcedLocalCsizeOffset: forcedLocalCsizeOffset ?? this.forcedLocalCsizeOffset,
      );
}

List<_ZipEntry> _sampleEntries() => [
      _ZipEntry('AndroidManifest.xml', _patternBytes(2048, 7)),
      _ZipEntry('resources.arsc', _patternBytes(4096, 11)),
      _ZipEntry('classes.dex', _patternBytes(200 * 1024, 23)),
      _ZipEntry('lib/arm64-v8a/libapp.so', _patternBytes(350 * 1024, 31)),
      _ZipEntry('META-INF/MANIFEST.MF', _patternBytes(256, 3)),
      _ZipEntry('META-INF/CERT.RSA', _patternBytes(512, 5)),
    ];

/// Bytes pseudoaleatorios deterministas y poco comprimibles (el APK de prueba
/// debe superar el mínimo de 512 KB que exige el verificador).
Uint8List _patternBytes(int length, int seed) {
  final bytes = Uint8List(length);
  var state = seed * 7919 + 13;
  for (var i = 0; i < length; i++) {
    state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
    bytes[i] = (state >> 16) & 0xFF;
  }
  return bytes;
}

Uint8List _buildZip(List<_ZipEntry> entries) {
  final output = BytesBuilder();
  final central = BytesBuilder();
  final codec = ZLibCodec(raw: true);

  for (final entry in entries) {
    final nameBytes = entry.name.codeUnits;
    final compressed = codec.encode(entry.data);
    final crc = _crc32(entry.data);
    final localOffset = output.length;

    final local = BytesBuilder();
    local.add(_u32le(0x04034b50));
    local.add(_u16le(20));
    local.add(_u16le(0));
    local.add(_u16le(8));
    local.add(_u16le(0));
    local.add(_u16le(0));
    local.add(_u32le(crc));
    local.add(_u32le(compressed.length + (entry.forcedLocalCsizeOffset ?? 0)));
    local.add(_u32le(entry.data.length));
    local.add(_u16le(nameBytes.length));
    local.add(_u16le(0));
    local.add(nameBytes);
    local.add(compressed);
    output.add(local.toBytes());

    central.add(_u32le(0x02014b50));
    central.add(_u16le(20));
    central.add(_u16le(20));
    central.add(_u16le(0));
    central.add(_u16le(8));
    central.add(_u16le(0));
    central.add(_u16le(0));
    central.add(_u32le(crc));
    central.add(_u32le(compressed.length));
    central.add(_u32le(entry.data.length));
    central.add(_u16le(nameBytes.length));
    central.add(_u16le(0));
    central.add(_u16le(0));
    central.add(_u16le(0));
    central.add(_u16le(0));
    central.add(_u32le(0));
    central.add(_u32le(localOffset));
    central.add(nameBytes);
  }

  final centralBytes = central.toBytes();
  final centralOffset = output.length;
  output.add(centralBytes);

  final eocd = BytesBuilder();
  eocd.add(_u32le(0x06054b50));
  eocd.add(_u16le(0));
  eocd.add(_u16le(0));
  eocd.add(_u16le(entries.length));
  eocd.add(_u16le(entries.length));
  eocd.add(_u32le(centralBytes.length));
  eocd.add(_u32le(centralOffset));
  eocd.add(_u16le(0));
  output.add(eocd.toBytes());

  return output.toBytes();
}

void _corruptEntryData(Uint8List zip, String entryName) {
  final nameBytes = entryName.codeUnits;
  final index = _indexOf(zip, nameBytes);
  if (index < 0) throw StateError('Entrada $entryName no encontrada en el ZIP de prueba');
  // 0xFF invalida la cabecera del bloque deflate (BTYPE=3).
  zip[index + nameBytes.length] = 0xFF;
}

int _indexOf(List<int> haystack, List<int> needle) {
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var match = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return i;
  }
  return -1;
}

final Uint32List _crcTable = _buildCrcTable();

Uint32List _buildCrcTable() {
  final table = Uint32List(256);
  for (var i = 0; i < 256; i++) {
    var c = i;
    for (var j = 0; j < 8; j++) {
      c = (c & 1) == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    table[i] = c & 0xFFFFFFFF;
  }
  return table;
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

List<int> _u16le(int value) => [value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32le(int value) => [
      value & 0xFF,
      (value >> 8) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 24) & 0xFF,
    ];
