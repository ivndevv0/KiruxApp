import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class ApkVerificationResult {
  const ApkVerificationResult({
    required this.isValid,
    required this.message,
    this.failedEntry,
    this.totalEntries = 0,
    this.verifiedEntries = 0,
    this.sha256,
  });

  factory ApkVerificationResult.invalid(
    String message, {
    String? failedEntry,
    int totalEntries = 0,
    int verifiedEntries = 0,
    String? sha256,
  }) {
    return ApkVerificationResult(
      isValid: false,
      message: message,
      failedEntry: failedEntry,
      totalEntries: totalEntries,
      verifiedEntries: verifiedEntries,
      sha256: sha256,
    );
  }

  factory ApkVerificationResult.valid({
    required String message,
    int totalEntries = 0,
    int verifiedEntries = 0,
    String? sha256,
  }) {
    return ApkVerificationResult(
      isValid: true,
      message: message,
      totalEntries: totalEntries,
      verifiedEntries: verifiedEntries,
      sha256: sha256,
    );
  }

  /// `true` cuando el APK es un ZIP íntegro, firmado y con todos sus datos
  /// descomprimibles (apto para entregar al instalador de Android).
  final bool isValid;

  /// Descripción legible del resultado (se muestra en la interfaz).
  final String message;

  /// Nombre de la entrada interna que falló, si aplica.
  final String? failedEntry;

  final int totalEntries;
  final int verifiedEntries;
  final String? sha256;

  @override
  String toString() => '${isValid ? 'APK válido' : 'APK inválido'}: $message';
}

/// Verifica que un `.apk` descargado sea un paquete realmente instalable.
///
/// Android rechaza la instalación con «No se instaló la app porque parece que el
/// paquete no es válido» (INSTALL_FAILED_INVALID_APK) cuando:
///  * cualquier entrada del ZIP está dañada (deflate incompleto o CRC erróneo),
///  * el tamaño declarado en la cabecera local no coincide con el directorio
///    central (APK reconstruido o re-firmado a mano),
///  * el archivo está truncado o el APK no está firmado.
///
/// Se validan esos casos *antes* de entregar el archivo al instalador, de modo
/// que la app puede descartar el paquete y probar otro espejo de descarga.
class ApkVerifier {
  ApkVerifier._();

  static final Uint32List _crcTable = _buildCrcTable();

  static Uint32List _buildCrcTable() {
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

  static int _crc32(List<int> bytes, [int previous = 0]) {
    var crc = previous ^ 0xFFFFFFFF;
    for (var i = 0; i < bytes.length; i++) {
      crc = _crcTable[(crc ^ bytes[i]) & 0xFF] ^ (crc >> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static String formatMb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';

  /// Verifica el archivo [filePath].
  ///
  /// [expectedSize] y [expectedSha256] son opcionales pero, cuando el manifiesto
  /// de actualizaciones los publica, se exige coincidencia exacta.
  /// [onEntry] permite mostrar progreso mientras se recorre el ZIP.
  static Future<ApkVerificationResult> verifyFile(
    String filePath, {
    int expectedSize = 0,
    String? expectedSha256,
    bool requireSignature = true,
    void Function(int index, int total, String entry)? onEntry,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return ApkVerificationResult.invalid('El paquete APK descargado no existe en el dispositivo.');
    }

    final length = await file.length();
    if (length < 512 * 1024) {
      return ApkVerificationResult.invalid(
        'La descarga está incompleta (${formatMb(length)} recibidos).',
      );
    }

    if (expectedSize > 0 && length != expectedSize) {
      return ApkVerificationResult.invalid(
        'El paquete pesa ${formatMb(length)} y el servidor publicó ${formatMb(expectedSize)}: descarga corrupta o incompleta.',
      );
    }

    String? digest;
    try {
      digest = (await sha256.bind(file.openRead()).first).toString().toLowerCase();
    } catch (_) {
      digest = null;
    }
    if (expectedSha256 != null && expectedSha256.trim().isNotEmpty) {
      if (digest == null) {
        return ApkVerificationResult.invalid('No se pudo calcular el hash SHA-256 del APK.');
      }
      if (digest != expectedSha256.trim().toLowerCase()) {
        return ApkVerificationResult.invalid(
          'El hash SHA-256 del APK no coincide con el publicado: el archivo está dañado o fue alterado.',
          sha256: digest,
        );
      }
    }

    final raf = await file.open();
    try {
      final head = await _readAt(raf, 0, 4);
      if (head == null || _u32(head, 0) != 0x04034b50) {
        return ApkVerificationResult.invalid(
          'El archivo descargado no es un APK (cabecera ZIP ausente).',
          sha256: digest,
        );
      }

      final tailLength = length < 66000 ? length : 66000;
      final tailStart = length - tailLength;
      final tail = await _readAt(raf, tailStart, tailLength);
      if (tail == null) {
        return ApkVerificationResult.invalid('No se pudo leer el final del APK.', sha256: digest);
      }

      var eocdInTail = -1;
      for (var i = tail.length - 22; i >= 0; i--) {
        if (tail[i] == 0x50 && tail[i + 1] == 0x4b && tail[i + 2] == 0x05 && tail[i + 3] == 0x06) {
          eocdInTail = i;
          break;
        }
      }
      if (eocdInTail < 0) {
        return ApkVerificationResult.invalid(
          'El APK está truncado o su directorio final está dañado.',
          sha256: digest,
        );
      }

      final eocdOffset = tailStart + eocdInTail;
      final totalEntries = _u16(tail, eocdInTail + 10);
      final cdSize = _u32(tail, eocdInTail + 12);
      final cdOffset = _u32(tail, eocdInTail + 16);

      if (cdOffset == 0xFFFFFFFF || cdSize == 0xFFFFFFFF) {
        return ApkVerificationResult.invalid(
          'El APK usa formato Zip64, no soportado al verificar.',
          sha256: digest,
        );
      }
      if (totalEntries == 0 || cdSize < 46 || cdOffset < 22 || cdOffset + cdSize > eocdOffset) {
        return ApkVerificationResult.invalid(
          'El directorio central del APK está truncado o es inconsistente.',
          sha256: digest,
        );
      }

      final cd = await _readAt(raf, cdOffset, cdSize);
      if (cd == null) {
        return ApkVerificationResult.invalid(
          'No se pudo leer el directorio central del APK.',
          sha256: digest,
        );
      }

      var cursor = 0;
      var verified = 0;
      var hasV1Signature = false;

      for (var index = 0; index < totalEntries; index++) {
        if (cursor + 46 > cd.length || _u32(cd, cursor) != 0x02014b50) {
          return ApkVerificationResult.invalid(
            'Directorio central dañado en la entrada ${index + 1}.',
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final flags = _u16(cd, cursor + 8);
        final method = _u16(cd, cursor + 10);
        final crcExpected = _u32(cd, cursor + 16);
        final csize = _u32(cd, cursor + 20);
        final usize = _u32(cd, cursor + 24);
        final nameLen = _u16(cd, cursor + 28);
        final extraLen = _u16(cd, cursor + 30);
        final commentLen = _u16(cd, cursor + 32);
        final localOffset = _u32(cd, cursor + 42);

        if (cursor + 46 + nameLen + extraLen + commentLen > cd.length) {
          return ApkVerificationResult.invalid(
            'Directorio central truncado en la entrada ${index + 1}.',
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final name = String.fromCharCodes(cd, cursor + 46, cursor + 46 + nameLen);
        final upperName = name.toUpperCase();
        if (upperName.startsWith('META-INF/') &&
            (upperName.endsWith('.RSA') || upperName.endsWith('.DSA') || upperName.endsWith('.EC'))) {
          hasV1Signature = true;
        }

        if (csize == 0xFFFFFFFF || usize == 0xFFFFFFFF) {
          return ApkVerificationResult.invalid(
            'La entrada "$name" usa Zip64, no soportado al verificar.',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        if (localOffset + 30 > cdOffset) {
          return ApkVerificationResult.invalid(
            'La entrada "$name" apunta fuera del archivo (APK dañado).',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final local = await _readAt(raf, localOffset, 30);
        if (local == null || _u32(local, 0) != 0x04034b50) {
          return ApkVerificationResult.invalid(
            'Cabecera local dañada en la entrada "$name".',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final localFlags = _u16(local, 6);
        final localMethod = _u16(local, 8);
        final localCsize = _u32(local, 18);
        final localUsize = _u32(local, 22);
        final localNameLen = _u16(local, 26);
        final localExtraLen = _u16(local, 28);
        final dataStart = localOffset + 30 + localNameLen + localExtraLen;

        if (localMethod != method) {
          return ApkVerificationResult.invalid(
            'La entrada "$name" declara compresiones distintas entre cabeceras (APK reconstruido).',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final usesDataDescriptor = (flags & 0x08) != 0 || (localFlags & 0x08) != 0;
        if (!usesDataDescriptor && (localCsize != csize || localUsize != usize)) {
          return ApkVerificationResult.invalid(
            'La entrada "$name" tiene tamaños inconsistentes entre la cabecera local y el índice central: el APK fue reconstruido o está dañado.',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        if (dataStart + csize > cdOffset) {
          return ApkVerificationResult.invalid(
            'La entrada "$name" excede el tamaño del archivo (APK truncado).',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        final compressed = csize == 0 ? Uint8List(0) : await _readAt(raf, dataStart, csize);
        if (compressed == null) {
          return ApkVerificationResult.invalid(
            'No se pudieron leer los datos de "$name".',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        List<int> content;
        if (method == 0) {
          content = compressed;
        } else if (method == 8) {
          try {
            content = ZLibCodec(raw: true).decode(compressed);
          } catch (_) {
            return ApkVerificationResult.invalid(
              'Los datos comprimidos de "$name" están dañados: el paquete APK no es válido.',
              failedEntry: name,
              totalEntries: totalEntries,
              verifiedEntries: verified,
              sha256: digest,
            );
          }
        } else {
          return ApkVerificationResult.invalid(
            'La entrada "$name" usa un método de compresión no soportado ($method).',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        if (content.length != usize) {
          return ApkVerificationResult.invalid(
            'El contenido de "$name" no coincide con el tamaño declarado (APK dañado).',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        if (_crc32(content) != crcExpected) {
          return ApkVerificationResult.invalid(
            'La verificación CRC de "$name" falló: el paquete APK está dañado.',
            failedEntry: name,
            totalEntries: totalEntries,
            verifiedEntries: verified,
            sha256: digest,
          );
        }

        verified++;
        onEntry?.call(index + 1, totalEntries, name);
        cursor += 46 + nameLen + extraLen + commentLen;
      }

      final hasV2Signature = _hasApkSigningBlock(raf, cdOffset);
      if (requireSignature && !hasV1Signature && !hasV2Signature) {
        return ApkVerificationResult.invalid(
          'El APK no está firmado: Android lo rechazará al instalar.',
          totalEntries: totalEntries,
          verifiedEntries: verified,
          sha256: digest,
        );
      }

      return ApkVerificationResult.valid(
        message: 'APK verificado correctamente ($verified/$totalEntries entradas, '
            '${formatMb(length)}${hasV1Signature || hasV2Signature ? ', firmado' : ''}).',
        totalEntries: totalEntries,
        verifiedEntries: verified,
        sha256: digest,
      );
    } catch (e) {
      return ApkVerificationResult.invalid('No se pudo verificar el APK: $e', sha256: digest);
    } finally {
      try {
        await raf.close();
      } catch (_) {}
    }
  }

  /// El bloque de firma APK v2/v3 (magic `APK Sig Block 42`) termina justo
  /// antes del directorio central.
  static bool _hasApkSigningBlock(RandomAccessFile raf, int cdOffset) {
    if (cdOffset < 16) return false;
    try {
      raf.setPositionSync(cdOffset - 16);
      final magic = raf.readSync(16);
      return magic.length == 16 && String.fromCharCodes(magic) == 'APK Sig Block 42';
    } catch (_) {
      return false;
    }
  }

  static Future<Uint8List?> _readAt(RandomAccessFile raf, int position, int length) async {
    if (length < 0) return null;
    await raf.setPosition(position);
    final bytes = await raf.read(length);
    if (bytes.length != length) return null;
    return bytes;
  }

  static int _u16(Uint8List bytes, int offset) =>
      bytes[offset] | (bytes[offset + 1] << 8);

  static int _u32(Uint8List bytes, int offset) =>
      (bytes[offset] |
              (bytes[offset + 1] << 8) |
              (bytes[offset + 2] << 16) |
              (bytes[offset + 3] << 24)) &
          0xFFFFFFFF;
}
