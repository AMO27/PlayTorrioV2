import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart';

/// Tiny file log so a failure can be read afterwards instead of retyped.
/// On Windows it writes `playtorrio-debug.log` next to the app's exe; on other
/// platforms it does nothing. It never throws and keeps itself under ~400 KB.
class DebugLog {
  DebugLog._();

  static const int _maxBytes = 400 * 1024;
  static File? _file;

  static File? _open() {
    if (!Platform.isWindows) return null;
    return _file ??= File(
        '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}playtorrio-debug.log');
  }

  static bool _installed = false;

  // Lines the app prints through debugPrint that look like a problem.
  static final RegExp _looksLikeProblem = RegExp(
      r'error|exception|fail|timed out|timeout|refused|blocked|denied|'
      r'not found|could not|couldn.t|unable|crash|fatal|invalid|unauthorized|'
      r'forbidden|(?:http|status)\D{0,6}[45]\d\d\b',
      caseSensitive: false);

  /// Sends every uncaught error, every Flutter framework error and every
  /// debugPrint line that looks like a problem to the log file, for the whole
  /// app (music, anime, movies, books, games and the rest). Call once at start.
  static void install() {
    if (_installed || !Platform.isWindows) return;
    _installed = true;
    write('app', 'started');

    final previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      write('flutter',
          '${details.exceptionAsString()} | ${_shortStack(details.stack)}');
      if (previousFlutterHandler != null) {
        previousFlutterHandler(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    final previousDispatcherHandler = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      write('uncaught', '$error | ${_shortStack(stack)}');
      return previousDispatcherHandler?.call(error, stack) ?? false;
    };

    final previousDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null && _looksLikeProblem.hasMatch(message)) {
        write('log', message.replaceAll('\n', ' | '));
      }
      previousDebugPrint(message, wrapWidth: wrapWidth);
    };
  }

  static String _shortStack(StackTrace? st) {
    if (st == null) return '';
    return st.toString().split('\n').take(4).join(' <- ');
  }

  // Lines wait here and are written together, off the UI thread. The old
  // version did a blocking write + flush for every line, which (with an
  // antivirus scanning each write) froze the app whenever something logged a lot.
  static final List<String> _pending = <String>[];
  static Timer? _flushTimer;
  static bool _flushing = false;
  static int _flushCount = 0;
  static String _lastMessage = '';
  static DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  static int _suppressed = 0;
  static DateTime _windowStart = DateTime.fromMillisecondsSinceEpoch(0);
  static int _inWindow = 0;

  static void write(String area, String message) {
    try {
      if (_open() == null) return;
      final now = DateTime.now();

      // Same line repeated within 2 s: count it instead of writing it again.
      final key = '$area|$message';
      if (key == _lastMessage && now.difference(_lastAt).inSeconds < 2) {
        _suppressed++;
        return;
      }
      if (_suppressed > 0) {
        _pending.add('${_lastAt.toIso8601String()} [log] (last line repeated $_suppressed more times)\n');
        _suppressed = 0;
      }
      _lastMessage = key;
      _lastAt = now;

      // At most 40 lines per second; the rest are dropped (a loop shouldn't fill the disk).
      if (now.difference(_windowStart).inMilliseconds > 1000) {
        _windowStart = now;
        _inWindow = 0;
      }
      final urgent = area == 'uncaught' || area == 'flutter';
      if (++_inWindow > 40 && !urgent) return;

      _pending.add('${now.toIso8601String()} [$area] $message\n');
      // Real crashes go out quickly; everything else is batched for about a second.
      _flushTimer ??= Timer(
          urgent ? const Duration(milliseconds: 100) : const Duration(seconds: 1),
          _flush);
    } catch (_) {
      // Logging must never break the app.
    }
  }

  static Future<void> _flush() async {
    _flushTimer = null;
    if (_flushing || _pending.isEmpty) return;
    _flushing = true;
    try {
      final f = _open();
      if (f == null) return;
      final text = _pending.join();
      _pending.clear();
      await f.writeAsString(text, mode: FileMode.append, flush: false);
      // Check the size only now and then, not on every write.
      if (++_flushCount % 20 == 0 && await f.length() > _maxBytes) {
        final all = await f.readAsString();
        await f.writeAsString(all.substring(all.length ~/ 2));
      }
    } catch (_) {
      // Logging must never break the app.
    } finally {
      _flushing = false;
      if (_pending.isNotEmpty) _flushTimer ??= Timer(const Duration(seconds: 1), _flush);
    }
  }
}
