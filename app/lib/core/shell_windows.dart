import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// ShellExecute from this (foreground) process, so the UAC prompt comes up on
/// top instead of blinking in the taskbar.
class Shell {
  Shell._();

  static final _shell32 = DynamicLibrary.open('shell32.dll');
  static final _user32 = DynamicLibrary.open('user32.dll');

  static final _shellExecute = _shell32
      .lookupFunction<_ShellExecuteNative, _ShellExecuteDart>('ShellExecuteW');
  static final _foregroundWindow = _user32
      .lookupFunction<IntPtr Function(), int Function()>('GetForegroundWindow');

  static const _showNormal = 1;
  static const _accessDenied = 5;

  /// Starts [path] with admin rights. Returns false when the user declined the
  /// UAC prompt; throws on other errors. Blocks until the prompt is answered.
  static bool runElevated(String path) {
    final verb = 'runas'.toNativeUtf16();
    final file = path.replaceAll('/', r'\').toNativeUtf16();
    try {
      final code = _shellExecute(
        _foregroundWindow(),
        verb,
        file,
        nullptr,
        nullptr,
        _showNormal,
      );
      if (code > 32) return true;
      if (code == _accessDenied) return false;
      throw StateError('ShellExecute failed: $code');
    } finally {
      calloc
        ..free(verb)
        ..free(file);
    }
  }
}

typedef _ShellExecuteNative = IntPtr Function(
  IntPtr,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Int32,
);
typedef _ShellExecuteDart = int Function(
  int,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  Pointer<Utf16>,
  int,
);
