import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'ad_widget_stub.dart'
    if (dart.library.io) 'ad_banner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
  }
  try { initAds(); } catch (e) { debugPrint('Ads init error: $e'); }
  runApp(const FMApp());
}

class FMApp extends StatelessWidget {
  const FMApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FM App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const MainWebViewScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainWebViewScreen extends StatefulWidget {
  const MainWebViewScreen({super.key});

  @override
  State<MainWebViewScreen> createState() => _MainWebViewScreenState();
}

class _MainWebViewScreenState extends State<MainWebViewScreen>
    with WidgetsBindingObserver {
  late final WebViewController _controller;
  bool _pageLoading = true;
  final InterstitialAdManager _interstitialAdManager = InterstitialAdManager();

  final String _homeUrl = 'https://fm-app-latest.vercel.app/';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initWebView();
    if (!kIsWeb) _interstitialAdManager.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interstitialAdManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Re-inject JS to resume any paused audio/video when app comes back
      _controller.runJavaScript('''
        document.querySelectorAll('audio, video').forEach(el => {
          if (el.paused) el.play();
        });
      ''');
    }
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => setState(() => _pageLoading = true),
        onPageFinished: (_) => setState(() => _pageLoading = false),
        onWebResourceError: (_) => setState(() => _pageLoading = false),
        onNavigationRequest: (_) => NavigationDecision.navigate,
      ))
      ..loadRequest(Uri.parse(_homeUrl));
  }

  Future<void> _goHome() async {
    await _controller.loadRequest(Uri.parse(_homeUrl));
  }

  Future<void> _refresh() async {
    await _controller.reload();
  }

  Future<bool> _onWillPop() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return false;
    }
    if (!mounted) return false;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exit App'),
        content: const Text('Do you want to exit FM App?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: Colors.deepPurple.shade900,
        appBar: AppBar(
          backgroundColor: Colors.deepPurple.shade900,
          elevation: 0,
          centerTitle: true,
          // Tap logo to go home
          title: GestureDetector(
            onTap: _goHome,
            child: const Text(
              '🎵 FM App',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
                letterSpacing: 1.2,
              ),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: _refresh,
            ),
          ],
        ),
        body: Column(
          children: [
            // Thin loading bar
            if (_pageLoading)
              LinearProgressIndicator(
                backgroundColor: Colors.deepPurple.shade900,
                color: Colors.purpleAccent,
                minHeight: 2,
              ),

            // WebView with pull to refresh
            Expanded(
              child: RefreshIndicator(
                color: Colors.deepPurple,
                onRefresh: () async => await _refresh(),
                child: WebViewWidget(controller: _controller),
              ),
            ),

            // Ad banner
            if (!kIsWeb) const AdBannerWidget(),
          ],
        ),
      ),
    );
  }
}
