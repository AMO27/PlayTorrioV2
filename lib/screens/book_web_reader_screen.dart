import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../api/books_service.dart';
import '../api/local_server_service.dart';
import '../services/book_file.dart';
import '../services/book_progress_service.dart';
import '../utils/app_theme.dart';

/// Reads Kindle (MOBI/AZW3), FB2, CBZ and PDF books. EPUB has its own reader
/// (book_reader_screen.dart). The pages are drawn by assets/book_reader, served
/// from the app's own local server; its source is in tool/book_reader.
class BookWebReaderScreen extends StatefulWidget {
  final File file;
  final BookKind kind;
  final String title;
  final BookResult? bookResult;

  /// Where to resume, as reported earlier by the reader page.
  final String initialLocation;

  const BookWebReaderScreen({
    super.key,
    required this.file,
    required this.kind,
    required this.title,
    this.bookResult,
    this.initialLocation = '',
  });

  @override
  State<BookWebReaderScreen> createState() => _BookWebReaderScreenState();
}

class _TocEntry {
  final String label;
  final String href;
  final int depth;
  const _TocEntry(this.label, this.href, this.depth);
}

class _BookWebReaderScreenState extends State<BookWebReaderScreen> {
  final FocusNode _keyFocus = FocusNode();
  InAppWebViewController? _web;
  String? _token;
  WebUri? _url;

  bool _loading = true;
  String? _error;
  bool _showToolbar = true;
  bool _dark = true;
  int _fontSize = 16;
  bool _canResize = true;
  List<_TocEntry> _toc = [];

  String _location = '';
  String _label = '';
  double _fraction = 0;

  bool get _isPdf => widget.kind == BookKind.pdf;

  @override
  void initState() {
    super.initState();
    _location = widget.initialLocation;
    _start();
  }

  Future<void> _start() async {
    try {
      final server = LocalServerService();
      await server.start();
      if (server.port == 0) throw Exception('The app\'s local server is not running');
      final token = server.shareBook(widget.file);
      if (!mounted) {
        server.unshareBook(token);
        return;
      }
      setState(() {
        _token = token;
        _url = WebUri(Uri.parse('${server.baseUrl}/book-reader/reader.html').replace(
          queryParameters: {
            't': token,
            'kind': widget.kind.name,
            'dark': _dark ? '1' : '0',
            'font': '$_fontSize',
            if (_location.isNotEmpty) 'at': _location,
          },
        ).toString());
      });
    } catch (e) {
      _fail('$e');
    }
  }

  @override
  void dispose() {
    _save();
    final token = _token;
    if (token != null) LocalServerService().unshareBook(token);
    _keyFocus.dispose();
    super.dispose();
  }

  void _save() {
    final book = widget.bookResult;
    if (book == null || _loading || _error != null || _location.isEmpty) return;
    BookProgressService.instance.saveProgress(
      book: book,
      chapter: 0,
      scrollFraction: _fraction,
      filePath: widget.file.path,
      location: _location,
    );
  }

  void _fail(String message) {
    debugPrint('[BookReader] ${widget.kind.name} error: $message');
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  void _js(String code) => _web?.evaluateJavascript(source: code);
  void _next() => _js('BR.next()');
  void _prev() => _js('BR.prev()');

  void _setFont(int size) {
    setState(() => _fontSize = size);
    _js('BR.setFont($size)');
  }

  void _setDark(bool dark) {
    setState(() => _dark = dark);
    _js('BR.setDark($dark)');
  }

  void _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.pageDown) {
      _next();
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.pageUp) {
      _prev();
    }
  }

  Color get _bg => _dark ? const Color(0xFF0B0B12) : Colors.white;
  Color get _icon => _dark ? Colors.white70 : Colors.black54;
  Color get _text => _dark ? Colors.white : Colors.black87;
  Color get _subtext => _dark ? Colors.white54 : Colors.black54;

  @override
  Widget build(BuildContext context) {
    final url = _url;
    return Scaffold(
      backgroundColor: _bg,
      body: KeyboardListener(
        focusNode: _keyFocus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: _error != null
            ? _buildError()
            : Stack(
                children: [
                  if (url != null) Positioned.fill(child: SafeArea(child: _buildPage(url))),
                  if (_loading)
                    const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
                  if (_showToolbar || _loading) _buildTopBar(),
                  if (_showToolbar && !_loading) _buildBottomBar(),
                ],
              ),
      ),
    );
  }

  Widget _buildPage(WebUri url) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: url),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        transparentBackground: false,
        supportZoom: false,
        useShouldOverrideUrlLoading: true,
      ),
      onWebViewCreated: (controller) {
        _web = controller;
        controller.addJavaScriptHandler(
          handlerName: 'bookReady',
          callback: (args) {
            final data = Map<String, dynamic>.from(args.first as Map);
            final toc = (data['toc'] as List? ?? const []).map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return _TocEntry('${m['label']}', '${m['href']}', (m['depth'] as num? ?? 0).toInt());
            }).toList();
            if (!mounted) return;
            setState(() {
              _toc = toc;
              _canResize = data['canResize'] == true;
              _loading = false;
            });
          },
        );
        controller.addJavaScriptHandler(
          handlerName: 'bookProgress',
          callback: (args) {
            final data = Map<String, dynamic>.from(args.first as Map);
            if (!mounted) return;
            setState(() {
              _location = '${data['location'] ?? ''}';
              _fraction = (data['fraction'] as num? ?? 0).toDouble();
              _label = '${data['label'] ?? ''}';
            });
          },
        );
        controller.addJavaScriptHandler(
          handlerName: 'bookError',
          callback: (args) => _fail(args.isEmpty ? 'Unknown error' : '${args.first}'),
        );
        controller.addJavaScriptHandler(
          handlerName: 'toggleBar',
          callback: (_) {
            if (mounted) setState(() => _showToolbar = !_showToolbar);
          },
        );
      },
      // Links inside a book must not replace the reader with a website.
      shouldOverrideUrlLoading: (_, action) async {
        final target = action.request.url;
        final own = target == null ||
            target.scheme == 'blob' ||
            target.scheme == 'about' ||
            (target.host == url.host && target.port == url.port);
        return own ? NavigationActionPolicy.ALLOW : NavigationActionPolicy.CANCEL;
      },
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame == true) _fail(error.description);
      },
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            const Text('Failed to open book',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(_error!,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ColoredBox(
        color: _bg.withValues(alpha: 0.95),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back_rounded, color: _icon),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.title,
                          style: TextStyle(color: _text, fontWeight: FontWeight.w600, fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      if (_label.isNotEmpty)
                        Text(_label,
                            style: TextStyle(color: _subtext, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(_dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: _icon),
                  tooltip: _dark ? 'Light mode' : 'Dark mode',
                  onPressed: () => _setDark(!_dark),
                ),
                if (_toc.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.list_rounded, color: _icon),
                    tooltip: 'Chapters',
                    onPressed: _showChapters,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    Widget button(IconData icon, String tip, VoidCallback? onTap) =>
        IconButton(icon: Icon(icon), color: _icon, tooltip: tip, onPressed: onTap);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ColoredBox(
        color: _bg.withValues(alpha: 0.95),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              button(Icons.chevron_left_rounded, 'Previous page', _prev),
              if (_canResize) ...[
                button(_isPdf ? Icons.zoom_out_rounded : Icons.text_decrease_rounded,
                    _isPdf ? 'Zoom out' : 'Smaller text',
                    _fontSize > 10 ? () => _setFont(_fontSize - 2) : null),
                button(_isPdf ? Icons.zoom_in_rounded : Icons.text_increase_rounded,
                    _isPdf ? 'Zoom in' : 'Bigger text',
                    _fontSize < 48 ? () => _setFont(_fontSize + 2) : null),
              ],
              Text('${(_fraction * 100).round()}%', style: TextStyle(color: _subtext, fontSize: 12)),
              button(Icons.chevron_right_rounded, 'Next page', _next),
            ],
          ),
        ),
      ),
    );
  }

  void _showChapters() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A0B2E),
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.6,
        child: ListView.builder(
          itemCount: _toc.length,
          itemBuilder: (_, i) {
            final entry = _toc[i];
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.only(left: 20.0 + entry.depth * 16, right: 20),
              title: Text(entry.label, style: const TextStyle(color: Colors.white, fontSize: 13)),
              onTap: () {
                Navigator.pop(ctx);
                _web?.callAsyncJavaScript(
                  functionBody: 'await BR.goTo(href)',
                  arguments: {'href': entry.href},
                );
              },
            );
          },
        ),
      ),
    );
  }
}
