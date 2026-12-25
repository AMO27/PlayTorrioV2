import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../utils/app_theme.dart';

/// BatCave inside the app, for browsing by hand. It only displays the site: you
/// see (and pass) its browser check yourself like in any browser. Nothing here
/// reads or scrapes the pages.
class ComicBrowserScreen extends StatefulWidget {
  final String startUrl;
  const ComicBrowserScreen({super.key, this.startUrl = 'https://batcave.biz/'});

  @override
  State<ComicBrowserScreen> createState() => _ComicBrowserScreenState();
}

class _ComicBrowserScreenState extends State<ComicBrowserScreen> {
  InAppWebViewController? _controller;
  bool _loading = true;
  bool _canBack = false;

  /// Page zoom (1.0 = normal). Applied with CSS `zoom`, which WebView2 supports,
  /// and re-applied after every page load.
  double _zoom = 0.7;

  Future<void> _applyZoom() async {
    try {
      await _controller?.evaluateJavascript(
          source: "document.documentElement.style.zoom='${_zoom.toStringAsFixed(2)}';");
    } catch (e) {
      debugPrint('[ComicBrowser] zoom failed: $e');
    }
  }

  static const String _popupBlock = r"""
(function () {
  try {
    window.open = function () { return null; };
  } catch (e) {}
})();
""";

  bool _allowedHost(String host) =>
      host == 'batcave.biz' ||
      host.endsWith('.batcave.biz') ||
      // Cloudflare's own check pages
      host.endsWith('cloudflare.com') ||
      host.endsWith('challenges.cloudflare.com');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BatCave'),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: _canBack ? () => _controller?.goBack() : null,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
            onPressed: () => _controller?.reload(),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Row(
          children: [
            const SizedBox(width: 12),
            const Icon(Icons.zoom_out, size: 20),
            Expanded(
              child: Slider(
                value: _zoom,
                min: 0.3,
                max: 1.5,
                divisions: 24,
                label: '${(_zoom * 100).round()}%',
                onChanged: (v) {
                  setState(() => _zoom = v);
                  _applyZoom();
                },
              ),
            ),
            const Icon(Icons.zoom_in, size: 20),
            const SizedBox(width: 12),
          ],
        ),
      ),
      body: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(widget.startUrl)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              supportMultipleWindows: false,
              useShouldOverrideUrlLoading: true,
              disableDefaultErrorPage: true,
            ),
            initialUserScripts: UnmodifiableListView<UserScript>([
              UserScript(
                source: _popupBlock,
                injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                forMainFrameOnly: false,
              ),
            ]),
            onWebViewCreated: (c) => _controller = c,
            onCreateWindow: (_, action) async {
              debugPrint('[ComicBrowser] blocked pop-up: ${action.request.url}');
              return false;
            },
            shouldOverrideUrlLoading: (ctrl, action) async {
              if (action.isForMainFrame != true) {
                return NavigationActionPolicy.ALLOW;
              }
              final host = action.request.url?.host ?? '';
              if (host.isNotEmpty && !_allowedHost(host)) {
                debugPrint('[ComicBrowser] blocked redirect to ${action.request.url}');
                return NavigationActionPolicy.CANCEL;
              }
              return NavigationActionPolicy.ALLOW;
            },
            onLoadStart: (_, __) => setState(() => _loading = true),
            onLoadStop: (c, __) async {
              final back = await c.canGoBack();
              if (mounted) {
                setState(() {
                  _loading = false;
                  _canBack = back;
                });
              }
              await _applyZoom();
            },
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
        ],
      ),
    );
  }
}
