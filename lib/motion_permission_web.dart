import 'dart:js_interop';

/// 呼叫 index.html 內定義的全域 JS 函式,請求 iOS 的動作感測器權限。
@JS('flutterRequestMotionPermission')
external JSPromise<JSString> _flutterRequestMotionPermission();

Future<bool> requestMotionPermission() async {
  try {
    final result = await _flutterRequestMotionPermission().toDart;
    return result.toDart == 'granted';
  } catch (_) {
    return false;
  }
}