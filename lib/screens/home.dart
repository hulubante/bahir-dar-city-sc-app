import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';
import '../version.dart';
import 'matches.dart';
import 'news.dart';
import 'web.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int tab) goTab;
  const HomeScreen({super.key, required this.goTab});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? next;
  Map<String, dynamic>? last;
  List<Map<String, dynamic>> news = [];
  Map<String, dynamic>? standings;
  bool loading = true, failed = false, offline = false;
  Timer? tick;

  @override
  void initState() {
    super.initState();
    _load();
    tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (next != null && isLive(s(next!['status']))) _load(quiet: true);
      if (mounted) setState(() {}); // countdown
    });
  }

  @override
  void dispose() { tick?.cancel(); super.dispose(); }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() { loading = next == null && news.isEmpty; failed = false; });
    try {
      final rs = await Future.wait([
        Api.get(const {'a': 'next'}),
        Api.get(const {'a': 'fixtures'}),
        Api.get(const {'a': 'news', 'limit': '6'}),
        Api.get(const {'a': 'standings'}),
      ]);
      final fx = l(m(rs[1].data)['matches']).map((e) => m(e)).where(involvesUs).where((x) => s(x['status']) == 'ft').toList();
      if (!mounted) return;
      setState(() {
        next = rs[0].data == null ? null : m(rs[0].data);
        last = fx.isEmpty ? null : fx.last;
        final nd = m(rs[2].data);
        news = l(nd['items']).map((e) => m(e)).toList();
        standings = m(rs[3].data);
        offline = rs.any((r) => r.offline);
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() { loading = false; failed = next == null && news.isEmpty; });
    }
  }

  String _countdown(Map<String, dynamic> mt) {
    final when = DateTime.tryParse('${s(mt['date'])}T${s(mt['time']).length >= 5 ? s(mt['time']).substring(0, 5) : '15:00'}:00');
    if (when == null) return '';
    final d = when.difference(DateTime.now());
    if (d.isNegative) return '';
    if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
    return '${d.inHours}h ${d.inMinutes % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    final body = loading
        ? const Center(child: CircularProgressIndicator(color: sky))
        : failed
            ? ErrorView(onRetry: _load)
            : RefreshIndicator(
                color: sky,
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                  if (offline) const OfflineBar(),
                  if (next != null) _nextCard(next!),
                  if (!playStore) _fundCard(),
                  if (last != null) ...[
                    SectionTitle(t('last_result'), action: t('see_all'), onAction: () => widget.goTab(1)),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: MatchTile(last!)),
                  ],
                  if (news.isNotEmpty) ...[
                    SectionTitle(t('latest_news'), action: t('see_all'), onAction: () => widget.goTab(2)),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: NewsCardBig(news.first)),
                    for (final n in news.skip(1).take(4)) Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: NewsRow(n)),
                  ],
                  if (standings != null) _miniTable(standings!),
                ]),
              );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(children: [
          Image.asset('assets/crest_splash.png', height: 34, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          const SizedBox(width: 10),
          const Text('BAHIR DAR CITY', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5)),
        ]),
      ),
      body: body,
    );
  }

  Widget _nextCard(Map<String, dynamic> mt) {
    final live = isLive(s(mt['status']));
    final h = m(mt['home']), a = m(mt['away']);
    final cd = _countdown(mt);
    Widget side(Map<String, dynamic> tm) => Expanded(child: Column(children: [
          TeamLogo(tm, size: 58),
          const SizedBox(height: 8),
          Text(teamName(tm), textAlign: TextAlign.center, maxLines: 2,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
        ]));
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MatchScreen(id: i(mt['id'])))),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, Color(0xFF0B4F8C), sky]),
        ),
        child: Column(children: [
          Row(children: [
            Text((live ? t('live') : t('next_match')).toUpperCase(),
                style: TextStyle(color: live ? const Color(0xFFFF8A80) : Colors.white70, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const Spacer(),
            Text('${t('round')} ${s(mt['round'])}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            side(h),
            SizedBox(width: 110, child: Column(children: [
              if (live || s(mt['status']) == 'ft')
                Text('${s(mt['home_goals'])} - ${s(mt['away_goals'])}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900))
              else
                Text(s(mt['time']).length >= 5 ? s(mt['time']).substring(0, 5) : 'vs',
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(live ? (s(mt['status']) == 'ht' ? t('ht') : "${s(mt['minute'])}'") : niceDate(s(mt['date'])),
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              if (!live && cd.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                  child: Text(cd, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ])),
            side(a),
          ]),
          if (s(mt['stadium']).isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 12),
                child: Text(s(mt['stadium']), style: const TextStyle(color: Colors.white70, fontSize: 12))),
        ]),
      ),
    );
  }

  Widget _fundCard() {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WebScreen(title: t('fan_fund'), url: '${Api.site}/support'))),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, Color(0xFF16A34A)]),
        ),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.favorite, color: Color(0xFFDC2626)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('fan_fund').toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 2),
            Text(t('fan_fund_title'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(t('fan_fund_sub'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ])),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Text(t('give_now'), style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ]),
      ),
    );
  }

  Widget _miniTable(Map<String, dynamic> st) {
    final rows = l(st['rows']).map((e) => m(e)).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final us = rows.indexWhere((r) => i(r['is_us']) == 1);
    final from = us < 0 ? 0 : (us - 2).clamp(0, rows.length - 5 < 0 ? 0 : rows.length - 5).toInt();
    final part = rows.skip(from).take(5).toList();
    return Column(children: [
      SectionTitle(t('table'), action: t('see_all'), onAction: () => widget.goTab(1)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Card(child: Column(children: [
          for (final r in part)
            Container(
              color: i(r['is_us']) == 1 ? skyLight : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                SizedBox(width: 26, child: Text(s(r['pos']), style: const TextStyle(fontWeight: FontWeight.w800, color: navy))),
                TeamLogo(r, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(teamName(r), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: i(r['is_us']) == 1 ? FontWeight.w800 : FontWeight.w500, color: navy))),
                SizedBox(width: 34, child: Text(s(r['p']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54))),
                SizedBox(width: 40, child: Text(s(r['pts']), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900, color: navy))),
              ]),
            ),
        ])),
      ),
    ]);
  }
}
