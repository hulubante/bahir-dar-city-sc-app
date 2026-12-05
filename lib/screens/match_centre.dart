import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';
import 'matches.dart' show isLive, StandingsTable;
import 'news.dart' show NewsRow;

/// Match Centre (BeSoccer-style): scoreboard with possession rings and a running
/// clock, then tabs: Events · Line-ups · Stats · Table. Refreshes every 15 s while live.
class MatchScreen extends StatefulWidget {
  final int id;
  const MatchScreen({super.key, required this.id});
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

const Color _pitch1 = Color(0xFF3F9A3B);
const Color _pitch2 = Color(0xFF459F40);
const Color _yellow = Color(0xFFFACC15);
const Color _red = Color(0xFFDC2626);
const Color _green = Color(0xFF16A34A);
const Color _line = Color(0xFFE7ECF3);

class _MatchScreenState extends State<MatchScreen> {
  Map<String, dynamic>? data;
  dynamic table;
  bool offline = false, failed = false;
  Timer? refresh, tick;
  DateTime fetchedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && data != null && data!['clock'] != null) setState(() {});
    });
  }

  @override
  void dispose() {
    refresh?.cancel();
    tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get({'a': 'match', 'id': '${widget.id}'});
      if (!mounted) return;
      setState(() {
        data = m(r.data);
        offline = r.offline;
        failed = false;
        fetchedAt = DateTime.now();
      });
      refresh?.cancel();
      if (isLive(s(m(data!['match'])['status']))) refresh = Timer(const Duration(seconds: 15), _load);
      _loadTable();
    } catch (_) {
      if (mounted) setState(() => failed = data == null);
    }
  }

  Future<void> _loadTable() async {
    try {
      final sq = s(m(data?['season'])['squad']).isEmpty ? 'men' : s(m(data?['season'])['squad']);
      final r = await Api.get({'a': 'standings', 'squad': sq});
      if (mounted) setState(() => table = r.data);
    } catch (_) {}
  }

  String _clock() {
    final c = m(data?['clock']);
    if (c.isEmpty) return '';
    final secs = i(c['base']) * 60 + i(c['elapsed']) + DateTime.now().difference(fetchedAt).inSeconds;
    final mm = secs ~/ 60, ss = secs % 60;
    return '$mm:${ss.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (data == null) {
      return Scaffold(
        appBar: AppBar(title: Text(t('mc_title'))),
        body: failed ? ErrorView(onRetry: _load) : const Center(child: CircularProgressIndicator(color: sky)),
      );
    }
    final d = data!;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        appBar: AppBar(title: Text(t('mc_title'))),
        body: Column(children: [
          if (offline) const OfflineBar(),
          _Header(d: d, clock: _clock()),
          Material(
            color: navy,
            child: TabBar(
              isScrollable: false,
              indicatorColor: const Color(0xFFF2C14E),
              indicatorWeight: 3,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              tabs: [
                Tab(text: t('mc_events').toUpperCase()),
                Tab(text: t('mc_lineups').toUpperCase()),
                Tab(text: t('mc_stats').toUpperCase()),
                Tab(text: t('mc_table').toUpperCase()),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(children: [
              _wrap(_EventsTab(d: d)),
              _wrap(_LineupsTab(d: d)),
              _wrap(_StatsTab(d: d)),
              table == null ? const Center(child: CircularProgressIndicator(color: sky)) : StandingsTable(data: table),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _wrap(Widget child) => RefreshIndicator(
        color: sky,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 28), children: [child]),
      );
}

int _count(List<Map<String, dynamic>> ev, String type, String side) =>
    ev.where((e) => s(e['type']) == type && s(e['side']) == side).length;

List<Map<String, dynamic>> _events(Map<String, dynamic> d) => l(d['events']).map((e) => m(e)).toList();

String _short(String n) {
  final p = n.trim().split(RegExp(r'\s+'));
  return p.length > 1 && p[1].isNotEmpty ? '${p[0]} ${p[1][0]}.' : n;
}

String _initials(String n) =>
    n.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();

/* ---------------- header ---------------- */
class _Header extends StatelessWidget {
  final Map<String, dynamic> d;
  final String clock;
  const _Header({required this.d, required this.clock});

  @override
  Widget build(BuildContext context) {
    final mt = m(d['match']), st = m(d['stats']), ev = _events(d);
    final status = s(mt['status']);
    final live = isLive(status);
    final played = mt['home_goals'] != null;
    final pos = l(st['possession']);
    final ph = pos.length == 2 && pos[0] != null ? i(pos[0]) : null;
    final pa = pos.length == 2 && pos[1] != null ? i(pos[1]) : null;
    String label;
    if (status == 'ft') {
      label = t('mc_ft');
    } else if (status == 'ht') {
      label = t('ht');
    } else if (live) {
      label = t('live');
    } else if (status == 'postponed') {
      label = s(mt['status_label']);
    } else {
      label = '${niceDate(s(mt['date']))}${s(mt['time']).isNotEmpty ? ' · ${s(mt['time'])}' : ''}';
    }
    final comp = s(m(d['season'])['competition']);
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, Color(0xFF123A8C), Color(0xFF0F5FA8)]),
      ),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
      child: Column(children: [
        Text('${comp.isNotEmpty ? '$comp · ' : ''}${t('round')} ${s(mt['round'])}'.toUpperCase(),
            textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFBFE3F7), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: .6)),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _TeamRing(team: m(mt['home']), pc: ph, color: const Color(0xFFF87171),
              yc: _count(ev, 'yellow', 'home'), rc: _count(ev, 'red', 'home'), left: true)),
          SizedBox(
            width: 116,
            child: Column(children: [
              const SizedBox(height: 14),
              Text(played ? '${s(mt['home_goals'])} - ${s(mt['away_goals'])}' : 'VS',
                  style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 1)),
              if (clock.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 4),
                    child: Text(clock, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]))),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center,
                  style: TextStyle(color: live ? const Color(0xFF86EFAC) : Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
            ]),
          ),
          Expanded(child: _TeamRing(team: m(mt['away']), pc: pa, color: const Color(0xFF4ADE80),
              yc: _count(ev, 'yellow', 'away'), rc: _count(ev, 'red', 'away'), left: false)),
        ]),
        if (s(mt['stadium']).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10),
              child: Text(s(mt['stadium']), style: const TextStyle(color: Colors.white70, fontSize: 12))),
      ]),
    );
  }
}

class _TeamRing extends StatelessWidget {
  final Map<String, dynamic> team;
  final int? pc;
  final Color color;
  final int yc, rc;
  final bool left;
  const _TeamRing({required this.team, required this.pc, required this.color, required this.yc, required this.rc, required this.left});

  @override
  Widget build(BuildContext context) {
    Widget badge(int n, Color c, Color fg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          child: Text('$n', style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 12)),
        );
    return Stack(clipBehavior: Clip.none, children: [
      Column(children: [
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(
              width: 84,
              height: 84,
              child: CircularProgressIndicator(
                value: pc == null ? 1 : pc! / 100,
                strokeWidth: 5,
                color: pc == null ? Colors.white38 : color,
                backgroundColor: Colors.white24,
              ),
            ),
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: TeamLogo(team, size: 48),
            ),
          ]),
        ),
        if (pc != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('$pc%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        const SizedBox(height: 6),
        Text(teamName(team), textAlign: TextAlign.center, maxLines: 2,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14, height: 1.2)),
      ]),
      if (yc > 0) Positioned(top: 0, left: left ? 0 : null, right: left ? null : 0, child: badge(yc, _yellow, Colors.black)),
      if (rc > 0) Positioned(top: 24, left: left ? 0 : null, right: left ? null : 0, child: badge(rc, _red, Colors.white)),
    ]);
  }
}

/* ---------------- shared pieces ---------------- */
class _Box extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;
  const _Box({required this.title, this.trailing, required this.children});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _line))),
            child: Row(children: [
              Expanded(child: Text(title.toUpperCase(), style: const TextStyle(color: navy, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: .4))),
              if (trailing != null) trailing!,
            ]),
          ),
          ...children,
        ]),
      );
}

class _EmptyLine extends StatelessWidget {
  final String text;
  const _EmptyLine(this.text);
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(20),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)));
}

Widget _cardIcon(Color c, {double w = 12, double h = 16}) =>
    Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)));

Widget _evIcon(String type) {
  switch (type) {
    case 'goal':
    case 'penalty':
      return const Icon(Icons.sports_soccer, size: 20, color: navy);
    case 'own_goal':
      return const Icon(Icons.sports_soccer, size: 20, color: _red);
    case 'yellow':
      return _cardIcon(_yellow);
    case 'red':
      return _cardIcon(_red);
    case 'sub':
      return const Icon(Icons.swap_vert, size: 20, color: _green);
    default:
      return const Icon(Icons.circle, size: 6, color: Colors.black38);
  }
}

/// One row: home events on the left, away on the right, minute in the middle.
class _SideRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final Widget main;
  final Widget? sub;
  const _SideRow({required this.e, required this.main, this.sub});

  @override
  Widget build(BuildContext context) {
    final away = s(e['side']) == 'away';
    final who = Row(
      mainAxisAlignment: away ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (!away) SizedBox(width: 26, child: Center(child: _evIcon(s(e['type'])))),
        if (!away) const SizedBox(width: 6),
        Flexible(child: Column(crossAxisAlignment: away ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [main, if (sub != null) sub!])),
        if (away) const SizedBox(width: 6),
        if (away) SizedBox(width: 26, child: Center(child: _evIcon(s(e['type'])))),
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
      child: Row(children: [
        Expanded(child: away ? const SizedBox.shrink() : who),
        SizedBox(width: 52, child: Text(e['minute'] == null ? '' : "${s(e['minute'])}'", textAlign: TextAlign.center,
            style: const TextStyle(color: sky, fontWeight: FontWeight.w900, fontSize: 16))),
        Expanded(child: away ? who : const SizedBox.shrink()),
      ]),
    );
  }
}

Text _b(String v, {Color color = const Color(0xFF0F172A)}) => Text(v, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: color));
Text _small(String v, {Color color = Colors.black54}) => Text(v, style: TextStyle(fontSize: 12.5, color: color));

List<Map<String, dynamic>> _asc(Iterable<Map<String, dynamic>> it) {
  final list = it.toList();
  list.sort((a, b) {
    final c = i(a['minute']).compareTo(i(b['minute']));
    return c != 0 ? c : i(a['id']).compareTo(i(b['id']));
  });
  return list;
}

/* ---------------- Events tab ---------------- */
class _EventsTab extends StatelessWidget {
  final Map<String, dynamic> d;
  const _EventsTab({required this.d});

  @override
  Widget build(BuildContext context) {
    final ev = _events(d);
    final mt = m(d['match']);
    final goals = _asc(ev.where((e) => ['goal', 'penalty', 'own_goal'].contains(s(e['type']))));
    final cards = _asc(ev.where((e) => s(e['type']) == 'yellow' || s(e['type']) == 'red'));
    final subs = _asc(ev.where((e) => s(e['type']) == 'sub'));
    final tl = ev.where((e) => s(e['type']) != 'status' || s(e['text']).isNotEmpty).toList();
    final y = '${_count(ev, 'yellow', 'home')}-${_count(ev, 'yellow', 'away')}';
    final r = '${_count(ev, 'red', 'home')}-${_count(ev, 'red', 'away')}';
    final news = l(d['news']).map((e) => m(e)).toList();
    return Column(children: [
      if (d.containsKey('tickets'))
        ...(d['tickets'] == null ? const <Widget>[] : [m(d['tickets'])['free'] == true ? _FreeEntryBox(m(d['tickets'])) : const _TicketBox()])
      else if (s(mt['status']) == 'scheduled' && i(m(mt['home'])['is_us']) == 1)
        const _TicketBox(),
      if (news.isNotEmpty)
        _Box(title: t('mc_news'), children: [
          for (final n in news) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: NewsRow(n)),
          const SizedBox(height: 4),
        ]),
      _Box(title: t('mc_goals'), children: goals.isEmpty
          ? [_EmptyLine(t('mc_no_goals'))]
          : [
              for (final e in goals)
                _SideRow(
                  e: e,
                  main: _b(s(e['player'])),
                  sub: s(e['type']) == 'own_goal'
                      ? _small(t('mc_og'))
                      : s(e['type']) == 'penalty'
                          ? _small(t('mc_pen'))
                          : s(e['assist']).isNotEmpty
                              ? _small('${t('mc_assist')}: ${s(e['assist'])}')
                              : null,
                ),
            ]),
      _Box(
        title: t('mc_cards'),
        trailing: Row(children: [
          _cardIcon(_yellow, w: 10, h: 14), const SizedBox(width: 4), Text(y, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 12),
          _cardIcon(_red, w: 10, h: 14), const SizedBox(width: 4), Text(r, style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        children: cards.isEmpty ? [_EmptyLine(t('mc_no_cards'))] : [for (final e in cards) _SideRow(e: e, main: _b(s(e['player'])))],
      ),
      _Box(title: t('mc_subs'), children: subs.isEmpty
          ? [_EmptyLine(t('mc_no_subs'))]
          : [
              for (final e in subs)
                _SideRow(e: e, main: _b('▲ ${s(e['player'])}', color: _green), sub: _small('▼ ${s(e['player2'])}', color: _red)),
            ]),
      if (tl.isNotEmpty)
        _Box(title: t('mc_commentary'), children: [
          for (final e in tl) _CommentRow(e: e, home: teamName(m(mt['home'])), away: teamName(m(mt['away']))),
        ]),
    ]);
  }
}

class _CommentRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final String home, away;
  const _CommentRow({required this.e, required this.home, required this.away});

  @override
  Widget build(BuildContext context) {
    final type = s(e['type']);
    final p = s(e['player']);
    String head;
    switch (type) {
      case 'goal':
        head = 'GOAL! $p${s(e['assist']).isNotEmpty ? ' — ${t('mc_assist')} ${s(e['assist'])}' : ''}';
        break;
      case 'penalty':
        head = 'GOAL! $p (${t('mc_pen')})';
        break;
      case 'own_goal':
        head = '${t('mc_og')}: $p';
        break;
      case 'yellow':
        head = '${t('mc_yellow')}: $p';
        break;
      case 'red':
        head = '${t('mc_red')}: $p';
        break;
      case 'sub':
        head = '▲ $p  ▼ ${s(e['player2'])}';
        break;
      default:
        head = '';
    }
    final side = s(e['side']) == 'home' ? home : s(e['side']) == 'away' ? away : '';
    final key = ['goal', 'penalty', 'own_goal', 'red'].contains(type);
    return Container(
      color: key ? skyLight : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 40, child: Text(e['minute'] == null ? '' : "${s(e['minute'])}'", style: const TextStyle(color: sky, fontWeight: FontWeight.w900))),
        SizedBox(width: 28, child: Center(child: _evIcon(type))),
        const SizedBox(width: 6),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (head.isNotEmpty) Text(head, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (side.isNotEmpty && head.isNotEmpty) _small(side),
          if (s(e['text']).isNotEmpty) Text(s(e['text'])),
        ])),
      ]),
    );
  }
}

/* ---------------- Line-ups tab ---------------- */
class _LineupsTab extends StatelessWidget {
  final Map<String, dynamic> d;
  const _LineupsTab({required this.d});

  @override
  Widget build(BuildContext context) {
    final mt = m(d['match']), st = m(d['stats']);
    final us = i(m(mt['home'])['is_us']) == 1 ? 'home' : i(m(mt['away'])['is_us']) == 1 ? 'away' : '';
    final line = l(d['lineup']).map((e) => m(e)).toList();
    final off = m(st['officials']);
    final offRows = [
      ['referee', t('mc_referee')], ['var', 'VAR'], ['assistant1', t('mc_assistant')], ['assistant2', t('mc_assistant')], ['fourth', t('mc_fourth')],
    ].where((x) => s(off[x[0]]).isNotEmpty).toList();
    final officials = offRows.isEmpty
        ? const SizedBox.shrink()
        : _Box(title: t('mc_officials'), children: [
            for (final x in offRows)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(child: Text(s(off[x[0]]), style: const TextStyle(color: navy, fontWeight: FontWeight.w600))),
                  Text(x[1], style: const TextStyle(color: Colors.black54)),
                ]),
              ),
          ]);
    if (us.isEmpty || line.isEmpty) return Column(children: [_Box(title: t('mc_lineups'), children: [_EmptyLine(t('mc_no_lineup'))]), officials]);

    final mine = _events(d).where((e) => s(e['side']) == us).toList();
    final xi = line.where((p) => i(p['started']) == 1).toList();
    final bench = line.where((p) => i(p['started']) != 1).toList();
    final g = <String, List<Map<String, dynamic>>>{'GK': [], 'DF': [], 'MF': [], 'FW': []};
    for (final p in xi) {
      (g[s(p['position'])] ?? g['MF']!).add(p);
    }
    List<List<Map<String, dynamic>>> rows = [g['DF']!, g['MF']!, g['FW']!];
    final forms = l(st['formation']);
    final f = forms.length == 2 ? s(forms[us == 'home' ? 0 : 1]) : '';
    final parts = f.isEmpty ? <int>[] : f.split('-').map((x) => int.tryParse(x) ?? 0).toList();
    if (parts.length > 3 && !parts.contains(0) && parts.reduce((a, b) => a + b) == xi.length - g['GK']!.length &&
        parts.first == g['DF']!.length && parts.last == g['FW']!.length) {
      final mids = <List<Map<String, dynamic>>>[];
      var k = 0;
      for (final n in parts.sublist(1, parts.length - 1)) {
        final end = k + n > g['MF']!.length ? g['MF']!.length : k + n;
        mids.add(g['MF']!.sublist(k > end ? end : k, end));
        k += n;
      }
      rows = [g['DF']!, ...mids, g['FW']!];
    }
    final label = f.isNotEmpty ? f : [g['DF']!.length, g['MF']!.length, g['FW']!.length].where((n) => n > 0).join('-');
    final subOn = <String, String>{};
    for (final e in mine) {
      if (s(e['type']) == 'sub') subOn[s(e['player'])] = s(e['minute']);
    }
    final team = m(mt[us]);
    return Column(children: [
      _Box(
        title: teamName(team),
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: _PitchPainter(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
                  child: Stack(children: [
                    Column(children: [
                      for (final r in rows.reversed.where((r) => r.isNotEmpty)) _row(r, mine),
                      _row(g['GK']!, mine),
                    ]),
                    if (label.isNotEmpty)
                      Positioned(
                        left: 6,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: const Color(0xA6000000), borderRadius: BorderRadius.circular(16)),
                          child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ),
      if (bench.isNotEmpty)
        _Box(title: t('mc_bench'), children: [
          for (final p in bench)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                _Face(p: p, size: 40),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(9)),
                  child: Text(s(p['number']), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(s(p['name']), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (subOn.containsKey(s(p['name']))) _small("▲ ${subOn[s(p['name'])]}'", color: _green),
              ]),
            ),
        ]),
      officials,
    ]);
  }

  Widget _row(List<Map<String, dynamic>> ps, List<Map<String, dynamic>> mine) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final p in ps) Expanded(child: _PitchPlayer(p: p, mine: mine))]),
      );
}

class _Face extends StatelessWidget {
  final Map<String, dynamic> p;
  final double size;
  const _Face({required this.p, required this.size});
  @override
  Widget build(BuildContext context) {
    final url = img(p['photo']);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: skyLight, border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))]),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: url.isEmpty
          ? Text(_initials(s(p['name'])), style: TextStyle(color: navy, fontWeight: FontWeight.w900, fontSize: size * .32))
          : NetImage(url, width: size, height: size, fit: BoxFit.cover),
    );
  }
}

class _PitchPlayer extends StatelessWidget {
  final Map<String, dynamic> p;
  final List<Map<String, dynamic>> mine;
  const _PitchPlayer({required this.p, required this.mine});

  @override
  Widget build(BuildContext context) {
    final name = s(p['name']);
    final left = <Widget>[], right = <Widget>[];
    for (final e in mine) {
      final type = s(e['type']), min = s(e['minute']);
      if ((type == 'goal' || type == 'penalty') && s(e['player']) == name) right.add(const Icon(Icons.sports_soccer, size: 15, color: Colors.white));
      if (type == 'yellow' && s(e['player']) == name) left.add(_cardIcon(_yellow, w: 10, h: 13));
      if (type == 'red' && s(e['player']) == name) left.add(_cardIcon(_red, w: 10, h: 13));
      if (type == 'sub' && s(e['player2']) == name) left.add(_pill("▼$min'", _red));
      if (type == 'sub' && s(e['player']) == name) left.add(_pill("▲$min'", _green));
    }
    return Column(children: [
      SizedBox(
        width: 74,
        height: 62,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          _Face(p: p, size: 50),
          Positioned(
            top: 40,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _num(s(p['number']), const Color(0xFF0F172A)),
              if (i(p['captain']) == 1) ...[const SizedBox(width: 2), _num('C', sky)],
            ]),
          ),
          if (left.isNotEmpty) Positioned(left: 0, top: -2, child: Column(children: [for (final w in left) Padding(padding: const EdgeInsets.only(bottom: 2), child: w)])),
          if (right.isNotEmpty) Positioned(right: 2, top: -2, child: Column(children: right)),
        ]),
      ),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xE60F172A), borderRadius: BorderRadius.circular(10)),
        child: Text(_short(name), maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
      ),
    ]);
  }

  Widget _num(String v, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(9)),
        child: Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11, height: 1.5)),
      );

  Widget _pill(String v, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
        child: Text(v, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 9.5)),
      );
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stripe = size.height / 10;
    for (var k = 0; k < 10; k++) {
      canvas.drawRect(Rect.fromLTWH(0, k * stripe, size.width, stripe + 1), Paint()..color = k.isEven ? _pitch1 : _pitch2);
    }
    final p = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(Rect.fromLTWH(1, 1, size.width - 2, size.height - 2), p);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), p);
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.width * .13, p);
    final bw = size.width * .44, bh = size.height * .11;
    canvas.drawRect(Rect.fromLTWH((size.width - bw) / 2, 0, bw, bh), p);
    canvas.drawRect(Rect.fromLTWH((size.width - bw) / 2, size.height - bh, bw, bh), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/* ---------------- Stats tab ---------------- */
class _StatsTab extends StatelessWidget {
  final Map<String, dynamic> d;
  const _StatsTab({required this.d});

  @override
  Widget build(BuildContext context) {
    final st = m(d['stats']), ev = _events(d), mt = m(d['match']);
    bool has(String k) {
      final v = l(st[k]);
      return v.length == 2 && (v[0] != null || v[1] != null);
    }

    int v(String k, int side) => i(l(st[k])[side]);
    final played = mt['home_goals'] != null;
    Widget? r(String k, String lbl) => has(k) ? _StatRow(lbl: lbl, a: v(k, 0), b: v(k, 1)) : null;
    int? pct(int side) => has('passes') && has('passes_ok') && v('passes', side) > 0 ? (v('passes_ok', side) * 100 / v('passes', side)).round() : null;
    final groups = <String, List<Widget?>>{
      t('mc_general'): [
        has('possession') ? _StatRow(lbl: t('mc_possession'), a: v('possession', 0), b: v('possession', 1), percent: true) : null,
        r('offsides', t('mc_offsides')),
        r('corners', t('mc_corners')),
      ],
      t('mc_attack'): [
        r('shots', t('mc_shots')), r('on_target', t('mc_on_target')), r('off_target', t('mc_off_target')), r('blocked', t('mc_blocked')),
      ],
      t('mc_defence'): [r('tackles', t('mc_tackles')), r('saves', t('mc_saves'))],
      t('mc_distribution'): [
        r('passes', t('mc_passes')),
        has('passes_ok') ? _StatRow(lbl: t('mc_passes_ok'), a: v('passes_ok', 0), b: v('passes_ok', 1), pa: pct(0), pb: pct(1)) : null,
      ],
      t('mc_discipline'): [
        r('fouls', t('mc_fouls')),
        played || ev.isNotEmpty ? _StatRow(lbl: t('mc_yellow_cards'), a: _count(ev, 'yellow', 'home'), b: _count(ev, 'yellow', 'away')) : null,
        played || ev.isNotEmpty ? _StatRow(lbl: t('mc_red_cards'), a: _count(ev, 'red', 'home'), b: _count(ev, 'red', 'away')) : null,
      ],
    };
    final children = <Widget>[];
    groups.forEach((title, items) {
      final w = items.whereType<Widget>().toList();
      if (w.isEmpty) return;
      children.add(Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text(title.toUpperCase(), textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w800, letterSpacing: .6)),
      ));
      children.addAll(w);
    });
    final h = m(mt['home']), a = m(mt['away']);
    return _Box(
      title: s(h['short']).isNotEmpty ? s(h['short']) : teamName(h),
      trailing: Text(s(a['short']).isNotEmpty ? s(a['short']) : teamName(a), style: const TextStyle(color: navy, fontWeight: FontWeight.w900, fontSize: 15)),
      children: children.isEmpty ? [_EmptyLine(t('mc_no_stats'))] : [...children, const SizedBox(height: 10)],
    );
  }
}

class _StatRow extends StatelessWidget {
  final String lbl;
  final int a, b;
  final int? pa, pb;
  final bool percent;
  const _StatRow({required this.lbl, required this.a, required this.b, this.pa, this.pb, this.percent = false});

  @override
  Widget build(BuildContext context) {
    final w = percent ? 100 : (a > b ? a : b);
    final max = w == 0 ? 1 : w;
    Widget val(int n, int? p, bool win, Color c, bool right) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: win ? c : Colors.transparent, borderRadius: BorderRadius.circular(8)),
          child: Text(
            right ? '${p != null ? '($p%) ' : ''}$n${percent ? '%' : ''}' : '$n${percent ? '%' : ''}${p != null ? ' ($p%)' : ''}',
            style: TextStyle(fontWeight: FontWeight.w800, color: win ? Colors.white : const Color(0xFF0F172A)),
          ),
        );
    Widget bar(double f, Color c, bool alignRight) => Expanded(
          child: Container(
            height: 8,
            decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(8)),
            alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: f.clamp(0.0, 1.0),
              child: Container(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8))),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Column(children: [
        Row(children: [
          val(a, pa, a > b, navy, false),
          Expanded(child: Text(lbl, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5))),
          val(b, pb, b > a, sky, true),
        ]),
        const SizedBox(height: 6),
        Row(children: [bar(a / max, navy, true), const SizedBox(width: 8), bar(b / max, sky, false)]),
      ]),
    );
  }
}


/* ---------------- official tickets (EthioSport) ---------------- */
const _ticketUrl = 'https://ticket.ethiosport.pro/home';
const _ticketCats = [
  ['Cat.1', '', ''],
  ['Cat.2', 'Belay Zeleke', 'ETB 100'],
  ['Cat.3', 'Zenebaba', 'ETB 200'],
  ['Premium', '', 'ETB 400'],
  ['VIP', '', 'ETB 700'],
];

/// Women's home matches: entry is free, so no prices and no Buy button.
class _FreeEntryBox extends StatelessWidget {
  const _FreeEntryBox(this.tk);
  final Map<String, dynamic> tk;

  @override
  Widget build(BuildContext context) {
    final am = lang.value == 'am';
    final title = s(am && s(tk['title_am']).isNotEmpty ? tk['title_am'] : tk['title']);
    final note = s(am && s(tk['note_am']).isNotEmpty ? tk['note_am'] : tk['note']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          child: Row(children: [
            NetImage(img('/app/stadium-bahirdar.jpg'), width: 56, height: 38, radius: BorderRadius.circular(8)),
            const SizedBox(width: 10),
            Expanded(
              child: Text('🎟 ${title.isEmpty ? t('mc_free') : title}', style: const TextStyle(color: navy, fontWeight: FontWeight.w900, fontSize: 14)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: const Color(0xFF16A34A), borderRadius: BorderRadius.circular(20)),
              child: Text(t('mc_free_badge'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
            ),
          ]),
        ),
        if (note.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 10), child: Text(note, style: const TextStyle(color: Colors.black87, fontSize: 13))),
      ]),
    );
  }
}

class _TicketBox extends StatelessWidget {
  const _TicketBox();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Row(children: [
              NetImage(img('/app/stadium-bahirdar.jpg'), width: 56, height: 38, radius: BorderRadius.circular(8)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('🎟 ${t('mc_tickets')}', style: const TextStyle(color: navy, fontWeight: FontWeight.w900, fontSize: 14)),
                  Text(t('mc_tickets_sub'), style: const TextStyle(color: Colors.black54, fontSize: 11.5)),
                ]),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: navy, padding: const EdgeInsets.symmetric(horizontal: 16), minimumSize: const Size(0, 34)),
                onPressed: () => launchUrl(Uri.parse(_ticketUrl), mode: LaunchMode.externalApplication),
                child: Text(t('mc_buy'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in _ticketCats)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8), border: Border.all(color: _line)),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: c[0], style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (c[1].isNotEmpty) TextSpan(text: ' ${c[1]}', style: const TextStyle(color: Colors.black54, fontSize: 11)),
                    TextSpan(text: '  ${c[2].isEmpty ? '—' : c[2]}', style: const TextStyle(color: navy, fontWeight: FontWeight.w900)),
                  ]), style: const TextStyle(fontSize: 12.5)),
                ),
            ]),
          ),
        ]),
      );
}
