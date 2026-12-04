import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'strings.dart';

/// Club colours.
const Color navy = Color(0xFF0A2463);
const Color sky = Color(0xFF0288CD);
const Color skyLight = Color(0xFFE6F4FB);
const Color liveRed = Color(0xFFE53935);

ThemeData clubTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: sky, primary: navy, secondary: sky, surface: Colors.white);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF4F6FA),
    appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white, centerTitle: false, elevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: skyLight,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    cardTheme: const CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
    tabBarTheme: const TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Color(0xFFB8C4E0), indicatorColor: sky),
  );
}

/// Network picture with a calm placeholder.
class NetImage extends StatelessWidget {
  final String url;
  final double? width, height;
  final BoxFit fit;
  final BorderRadius? radius;
  const NetImage(this.url, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.radius});

  @override
  Widget build(BuildContext context) {
    final ph = Container(width: width, height: height, color: const Color(0xFFE3E8F0),
        child: const Icon(Icons.image_outlined, color: Color(0xFFB0BACB)));
    Widget w = url.isEmpty
        ? ph
        : CachedNetworkImage(imageUrl: url, width: width, height: height, fit: fit,
            placeholder: (_, __) => ph, errorWidget: (_, __, ___) => ph);
    if (radius != null) w = ClipRRect(borderRadius: radius!, child: w);
    return w;
  }
}

/// Team badge (falls back to the short name in a circle).
class TeamLogo extends StatelessWidget {
  final Map<String, dynamic> team;
  final double size;
  const TeamLogo(this.team, {super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final url = img(team['logo']);
    final short = s(team['short']).isNotEmpty ? s(team['short']) : (s(team['name']).isNotEmpty ? s(team['name']).substring(0, 1) : '?');
    final fallback = CircleAvatar(radius: size / 2, backgroundColor: skyLight,
        child: Text(short.length > 3 ? short.substring(0, 3) : short,
            style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: navy)));
    if (url.isEmpty) return fallback;
    return SizedBox(width: size, height: size,
        child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain, errorWidget: (_, __, ___) => fallback, placeholder: (_, __) => fallback));
  }
}

String teamName(Map<String, dynamic> team) {
  if (lang.value == 'am' && s(team['name_am']).isNotEmpty) return s(team['name_am']);
  return s(team['name']);
}

/// Loads data and shows loading, error-with-retry, offline note and pull-to-refresh.
class Loader extends StatefulWidget {
  final Map<String, String> query;
  final Widget Function(BuildContext context, dynamic data) builder;
  final bool scrollable;
  const Loader({super.key, required this.query, required this.builder, this.scrollable = true});

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  late Future<ApiResult> _f;

  @override
  void initState() {
    super.initState();
    _f = Api.get(widget.query);
  }

  @override
  void didUpdateWidget(Loader old) {
    super.didUpdateWidget(old);
    if (old.query.toString() != widget.query.toString()) _f = Api.get(widget.query);
  }

  Future<void> _reload() async {
    final f = Api.get(widget.query);
    setState(() => _f = f);
    try { await f; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiResult>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(color: sky));
        }
        if (snap.hasError || snap.data == null) {
          return ErrorView(onRetry: _reload);
        }
        final r = snap.data!;
        final child = widget.builder(context, r.data);
        final body = Column(children: [
          if (r.offline) const OfflineBar(),
          Expanded(child: child),
        ]);
        return RefreshIndicator(color: sky, onRefresh: _reload, child: widget.scrollable ? body : body);
      },
    );
  }
}

class OfflineBar extends StatelessWidget {
  const OfflineBar({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: const Color(0xFFFFF4D6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(children: [
          const Icon(Icons.cloud_off, size: 16, color: Color(0xFF8A6D1A)),
          const SizedBox(width: 8),
          Expanded(child: Text(t('offline'), style: const TextStyle(fontSize: 12, color: Color(0xFF8A6D1A)))),
        ]),
      );
}

class ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/crest_splash.png', width: 90, height: 90, errorBuilder: (_, __, ___) => const Icon(Icons.sports_soccer, size: 64, color: navy)),
            const SizedBox(height: 16),
            Text(t('no_connection'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: navy)),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(t('retry')),
                style: FilledButton.styleFrom(backgroundColor: sky)),
          ]),
        ),
      );
}

class Empty extends StatelessWidget {
  const Empty({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
        const SizedBox(height: 120),
        Center(child: Text(t('nothing'), style: const TextStyle(color: Colors.black54))),
      ]);
}

class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
        child: Row(children: [
          Expanded(child: Text(text.toUpperCase(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: navy))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!, style: const TextStyle(color: sky))),
        ]),
      );
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Sat 6 Dec" from "2026-12-06".
String niceDate(String ymd, {bool weekday = true}) {
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  return '${weekday ? '${_days[d.weekday - 1]} ' : ''}${d.day} ${_months[d.month - 1]}';
}

/// "4 Dec 2026" from an ISO date-time.
String newsDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}
