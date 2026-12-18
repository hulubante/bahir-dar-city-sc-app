import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../ui.dart';
import '../version.dart';

/// Shows a page of the club website inside the app (shop, membership, visit Bahir Dar).
/// Payment pages stay inside; other websites, phone numbers and Telegram links open in their own apps.
class WebScreen extends StatefulWidget {
  final String title;
  final String url;
  const WebScreen({super.key, required this.title, required this.url});
  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  late final WebViewController _c;
  int progress = 0;
  bool failed = false;

  static const _inside = ['bahirdarcitysc.com', 'chapa.co', 'chapaservices.net'];
  /* hides the website's own bottom bar and install prompts, which the app already replaces */
  static const _css = '.bdk-bnav,.bdk-app-bar,[data-bdk-app],.bdk-top,#bdkInvite{display:none!important}body{padding-bottom:0!important}#bdkHelp .th-fab{bottom:18px!important}#bdkHelp .th-win{bottom:84px!important}'
      /* Google Play build: no Fan Fund (donations) links */
      '${playStore ? 'a[href="/support"],a[href^="/support?"],a[href\$="bahirdarcitysc.com/support"]{display:none!important}' : ''}';

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) { if (mounted) setState(() => progress = p); },
        onPageStarted: (_) { if (mounted) setState(() => failed = false); },
        onPageFinished: (_) {
          _c.runJavaScript("(function(){var s=document.getElementById('bdk-inapp');if(!s){s=document.createElement('style');s.id='bdk-inapp';s.textContent='$_css';document.head.appendChild(s);}document.documentElement.classList.add('bdk-standalone');if(/[?&]help=1/.test(location.search)){var n=0,iv=setInterval(function(){var b=document.querySelector('#bdkHelp .th-fab');if(b&&!document.querySelector('#bdkHelp.open')){b.click();clearInterval(iv);}if(++n>40)clearInterval(iv);},250);}})();");
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => failed = true);
        },
        onNavigationRequest: (req) {
          final uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          final web = uri.scheme == 'http' || uri.scheme == 'https';
          final ours = web && _inside.any((d) => uri.host == d || uri.host.endsWith('.$d'));
          if (playStore && uri.path.startsWith('/support')) return NavigationDecision.prevent;
          if (ours) return NavigationDecision.navigate;
          launchUrl(uri, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _c.canGoBack()) {
          await _c.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: () => _c.reload())],
          bottom: progress < 100
              ? PreferredSize(preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(value: progress / 100, minHeight: 3, color: sky, backgroundColor: Colors.transparent))
              : null,
        ),
        body: failed ? ErrorView(onRetry: () { setState(() => failed = false); _c.reload(); }) : WebViewWidget(controller: _c),
      ),
    );
  }
}
