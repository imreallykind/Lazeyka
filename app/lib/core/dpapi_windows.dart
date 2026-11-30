import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Windows DPAPI for the current user (MVP-TZ section 5: subscriptions and keys
/// are not stored in plain text). Values are `enc1:` + base64.
class Dpapi {
  Dpapi._();

  static const _prefix = 'enc1:';
  static const _uiForbidden = 0x1;

  static final _crypt32 = DynamicLibrary.open('crypt32.dll');
  static final _kernel32 = DynamicLibrary.open('kernel32.dll');

  static final _protect = _crypt32.lookupFunction<_CryptNative, _CryptDart>(
    'CryptProtectData',
  );
  static final _unprotect = _crypt32.lookupFunction<_CryptNative, _CryptDart>(
    'CryptUnprotectData',
  );
  static final _localFree = _kernel32
      .lookupFunction<Pointer Function(Pointer), Pointer Function(Pointer)>(
        'LocalFree',
      );

  static String encrypt(String plain) =>
      _prefix + base64.encode(_run(_protect, utf8.encode(plain)));

  /// Values written before encryption existed are returned as they are.
  static String decrypt(String stored) => stored.startsWith(_prefix)
      ? utf8.decode(_run(_unprotect, base64.decode(stored.substring(5))))
      : stored;

  static Uint8List _run(_CryptDart call, List<int> data) {
    final input = calloc<_DataBlob>();
    final output = calloc<_DataBlob>();
    final bytes = calloc<Uint8>(data.isEmpty ? 1 : data.length);
    try {
      bytes.asTypedList(data.length).setAll(0, data);
      input.ref
        ..cbData = data.length
        ..pbData = bytes;
      if (call(
            input,
            nullptr,
            nullptr,
            nullptr,
            nullptr,
            _uiForbidden,
            output,
          ) ==
          0) {
        throw StateError('DPAPI failed');
      }
      final result = Uint8List.fromList(
        output.ref.pbData.asTypedList(output.ref.cbData),
      );
      _localFree(output.ref.pbData);
      return result;
    } finally {
      calloc
        ..free(bytes)
        ..free(input)
        ..free(output);
    }
  }
}

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;
  external Pointer<Uint8> pbData;
}

typedef _CryptNative = Int32 Function(
  Pointer<_DataBlob>,
  Pointer,
  Pointer,
  Pointer,
  Pointer,
  Uint32,
  Pointer<_DataBlob>,
);
typedef _CryptDart = int Function(
  Pointer<_DataBlob>,
  Pointer,
  Pointer,
  Pointer,
  Pointer,
  int,
  Pointer<_DataBlob>,
);
