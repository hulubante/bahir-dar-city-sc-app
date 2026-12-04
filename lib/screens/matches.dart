import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';

bool isLive(String st) => st == 'live1' || st == 'live2' || st == 'ht';

/// Score or kick-off time in the middle of a match row.
class ScoreBox extends StatelessWidget {
  final Map<String, dynamic> match;
  final bool big;
  const ScoreBox(this.match, {super.key, this.big = false});

  @override
  Widget build(BuildContext context) {
    final st = s(match['status']);
    final live = isLive(st);
    final played = st == 'ft' || live;
    final fs = big ? 30.0 : 18.0;
    String label;
    if (st == 'ht') {
      label = t('ht');
    } else if (live) {
      label = "${s(match['minute'])}'";
    } else if (st == 'ft') {
      label = t('ft');
    } else if (st == 'postponed') {
      label = t('postponed');
    } else {
      label = niceDate(s(match['date']));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (played)
        Container(
          padding: EdgeInsets.symmetric(horizontal: big ? 14 : 10, vertical: big ? 6 : 4),
          decoration: BoxDecoration(color: live ? liveRed : navy, borderRadius: BorderRadius.circular(8)),
          child: Text('${s(match['home_goals'])} - ${s(match['away_goals'])}',
              style: TextStyle(color: Colors.white, fontSize: fs, fontWeight: FontWeight.w800)),
        )
      else
        Text(s(match['time']).isEmpty ? '--:--' : s(match['time']).substring(0, s(match['time']).length >= 5 ? 5 : s(match['time']).length),
            style: TextStyle(fontSize: fs, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 4),
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (live) ...[const LiveDot(), const SizedBox(width: 4)],
        Text(label, style: TextStyle(fontSize: big ? 13 : 11, color: live ? liveRed : Colors.black54, fontWeight: live ? FontWeight.w700 : FontWeight.w500)),
      ]),
    ]);
  }
}

class LiveDot extends StatefulWidget {
  const LiveDot({super.key});
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: _c, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: liveRed, shape: BoxShape.circle)));
}

/// One match row (used in lists and on the home screen).
class MatchTile extends StatelessWidget {
  final Map<String, dynamic> match;
  const MatchTile(this.match, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = m(match['home']), a = m(match['away']);
    TextStyle ts(Map<String, dynamic> tm) => TextStyle(fontSize: 13.5, fontWeight: i(tm['is_us']) == 1 ? FontWeight.w800 : FontWeight.w600, color: navy);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MatchScreen(id: i(match['id'])))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(children: [
            Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(child: Text(teamName(h), textAlign: TextAlign.right, style: ts(h), maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              TeamLogo(h, size: 32),
            ])),
            SizedBox(width: 96, child: Center(child: ScoreBox(match))),
            Expanded(child: Row(children: [
              TeamLogo(a, size: 32),
              const SizedBox(width: 8),
              Flexible(child: Text(teamName(a), style: ts(a), maxLines: 2, overflow: TextOverflow.ellipsis)),
            ])),
          ]),
        ),
      ),
    );
  }
}

bool involvesUs(Map<String, dynamic> match) => i(m(match['home'])['is_us']) == 1 || i(m(match['away'])['is_us']) == 1;

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});
  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  String squad = 'men';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('matches')),
          actions: [SquadSwitch(value: squad, onChanged: (v) => setState(() => squad = v))],
          bottom: TabBar(tabs: [Tab(text: t('fixtures')), Tab(text: t('results')), Tab(text: t('table'))]),
        ),
        body: TabBarView(children: [
          Loader(key: ValueKey('fx$squad'), query: {'a': 'fixtures', 'squad': squad}, builder: (c, d) => _list(d, false)),
          Loader(key: ValueKey('rs$squad'), query: {'a': 'fixtures', 'squad': squad}, builder: (c, d) => _list(d, true)),
          Loader(key: ValueKey('tb$squad'), query: {'a': 'standings', 'squad': squad}, builder: (c, d) => StandingsTable(data: d)),
        ]),
      ),
    );
  }

  Widget _list(dynamic d, bool results) {
    var ms = l(m(d)['matches']).map((e) => m(e)).where(involvesUs).toList();
    if (results) {
      ms = ms.where((x) => s(x['status']) == 'ft').toList().reversed.toList();
    } else {
      ms = ms.where((x) => s(x['status']) != 'ft').toList();
    }
    if (ms.isEmpty) return const Empty();
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: ms.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, k) {
        final x = ms[k];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('${t('round')} ${s(x['round'])} · ${niceDate(s(x['date']))}${s(x['stadium']).isNotEmpty ? ' · ${s(x['stadium'])}' : ''}',
                style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ),
          MatchTile(x),
        ]);
      },
    );
  }
}

class SquadSwitch extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const SquadSwitch({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: SegmentedButton<String>(
          style: SegmentedButton.styleFrom(
            foregroundColor: Colors.white, selectedForegroundColor: navy, selectedBackgroundColor: Colors.white,
            side: const BorderSide(color: Colors.white54), visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          showSelectedIcon: false,
          segments: [ButtonSegment(value: 'men', label: Text(t('men'))), ButtonSegment(value: 'women', label: Text(t('women')))],
          selected: {value},
          onSelectionChanged: (v) => onChanged(v.first),
        ),
      );
}

class StandingsTable extends StatelessWidget {
  final dynamic data;
  final bool compact;
  const StandingsTable({super.key, required this.data, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final rows = l(m(data)['rows']).map((e) => m(e)).toList();
    if (rows.isEmpty) return const Empty();
    const hs = TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black54);
    Widget cell(String v, {double w = 30, TextStyle? st}) => SizedBox(width: w, child: Text(v, textAlign: TextAlign.center, style: st));
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
              child: Row(children: [
                cell('#', w: 26, st: hs), const SizedBox(width: 6), Expanded(child: Text(t('club').toUpperCase(), style: hs)),
                cell('P', st: hs), cell('W', st: hs), cell('D', st: hs), cell('L', st: hs), cell('GD', w: 34, st: hs), cell(t('pts'), w: 36, st: hs),
              ]),
            ),
            for (final r in rows)
              Container(
                color: i(r['is_us']) == 1 ? skyLight : null,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(children: [
                  cell(s(r['pos']), w: 26, st: const TextStyle(fontWeight: FontWeight.w800, color: navy)),
                  const SizedBox(width: 6),
                  TeamLogo(r, size: 22),
                  const SizedBox(width: 8),
                  Expanded(child: Text(teamName(r), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: i(r['is_us']) == 1 ? FontWeight.w800 : FontWeight.w500, color: navy))),
                  if (r['live'] == true) const Padding(padding: EdgeInsets.only(right: 4), child: LiveDot()),
                  cell(s(r['p'])), cell(s(r['w'])), cell(s(r['d'])), cell(s(r['l'])),
                  cell('${i(r['gd']) > 0 ? '+' : ''}${s(r['gd'])}', w: 34),
                  cell(s(r['pts']), w: 36, st: const TextStyle(fontWeight: FontWeight.w800, color: navy)),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

/// Match centre: score, events and line-ups. Refreshes every 30 s while live.
class MatchScreen extends StatefulWidget {
  final int id;
  const MatchScreen({super.key, required this.id});
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  Map<String, dynamic>? data;
  bool offline = false, failed = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() { timer?.cancel(); super.dispose(); }

  Future<void> _load() async {
    try {
      final r = await Api.get({'a': 'match', 'id': '${widget.id}'});
      if (!mounted) return;
      setState(() { data = m(r.data); offline = r.offline; failed = false; });
      final live = isLive(s(m(data!['match'])['status']));
      timer?.cancel();
      if (live) timer = Timer(const Duration(seconds: 30), _load);
    } catch (_) {
      if (mounted) setState(() => failed = data == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (data == null) {
      body = failed ? ErrorView(onRetry: _load) : const Center(child: CircularProgressIndicator(color: sky));
    } else {
      final mt = m(data!['match']);
      final h = m(mt['home']), a = m(mt['away']);
      final evs = l(data!['events']).map((e) => m(e)).toList();
      final lineup = l(data!['lineup']).map((e) => m(e)).toList();
      body = RefreshIndicator(
        color: sky,
        onRefresh: _load,
        child: ListView(children: [
          if (offline) const OfflineBar(),
          Container(
            color: navy,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(children: [
              Text('${t('round')} ${s(mt['round'])} · ${niceDate(s(mt['date']))}${s(mt['stadium']).isNotEmpty ? ' · ${s(mt['stadium'])}' : ''}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Column(children: [TeamLogo(h, size: 64), const SizedBox(height: 8),
                  Text(teamName(h), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))])),
                Theme(data: Theme.of(context).copyWith(), child: _HeaderScore(mt)),
                Expanded(child: Column(children: [TeamLogo(a, size: 64), const SizedBox(height: 8),
                  Text(teamName(a), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))])),
              ]),
            ]),
          ),
          if (evs.isNotEmpty) ...[
            SectionTitle(t('events')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(child: Column(children: [for (final e in evs) _EventRow(e)])),
            ),
          ],
          if (lineup.isNotEmpty) ...[
            SectionTitle(t('lineup')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _lineupGroup(t('starting'), lineup.where((p) => i(p['started']) == 1).toList()),
                _lineupGroup(t('subs'), lineup.where((p) => i(p['started']) != 1).toList()),
              ])),
            ),
          ],
          const SizedBox(height: 24),
        ]),
      );
    }
    return Scaffold(appBar: AppBar(title: Text(t('matches'))), body: body);
  }

  Widget _lineupGroup(String title, List<Map<String, dynamic>> ps) {
    if (ps.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 6),
        for (final p in ps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 30, child: Text(s(p['number']), style: const TextStyle(fontWeight: FontWeight.w800, color: sky))),
              Expanded(child: Text(s(p['name']))),
              Text(s(p['position']), style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ]),
          ),
      ]),
    );
  }
}

class _HeaderScore extends StatelessWidget {
  final Map<String, dynamic> mt;
  const _HeaderScore(this.mt);
  @override
  Widget build(BuildContext context) {
    final st = s(mt['status']);
    final live = isLive(st);
    final played = st == 'ft' || live;
    return SizedBox(
      width: 120,
      child: Column(children: [
        Text(played ? '${s(mt['home_goals'])} - ${s(mt['away_goals'])}' : (s(mt['time']).length >= 5 ? s(mt['time']).substring(0, 5) : 'vs'),
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: live ? liveRed : Colors.white24, borderRadius: BorderRadius.circular(20)),
          child: Text(live ? (st == 'ht' ? t('ht') : "${t('live')} ${s(mt['minute'])}'") : s(mt['status_label']),
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _EventRow extends StatelessWidget {
  final Map<String, dynamic> e;
  const _EventRow(this.e);

  @override
  Widget build(BuildContext context) {
    final type = s(e['type']);
    final home = s(e['side']) == 'home';
    IconData icon;
    Color color;
    switch (type) {
      case 'goal':
      case 'penalty':
        icon = Icons.sports_soccer; color = navy; break;
      case 'own_goal':
        icon = Icons.sports_soccer; color = liveRed; break;
      case 'yellow':
        icon = Icons.style; color = const Color(0xFFF9A825); break;
      case 'red':
      case 'second_yellow':
        icon = Icons.style; color = liveRed; break;
      case 'sub':
        icon = Icons.swap_horiz; color = sky; break;
      default:
        icon = Icons.info_outline; color = Colors.black45;
    }
    final who = s(e['player']);
    String extra = '';
    if (type == 'sub' && s(e['player2']).isNotEmpty) extra = '↓ ${s(e['player2'])}';
    if ((type == 'goal' || type == 'penalty') && s(e['assist']).isNotEmpty) extra = s(e['assist']);
    if (type == 'penalty') extra = extra.isEmpty ? '(P)' : '(P) · $extra';
    if (type == 'own_goal') extra = '(OG)';
    final text = who.isNotEmpty ? who : s(e['text']);
    final content = Column(
      crossAxisAlignment: home ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (extra.isNotEmpty) Text(extra, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(children: [
        Expanded(child: home ? content : const SizedBox.shrink()),
        SizedBox(
          width: 70,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 4),
            Text(e['minute'] == null ? '' : "${s(e['minute'])}'", style: const TextStyle(fontWeight: FontWeight.w800, color: navy)),
          ]),
        ),
        Expanded(child: home ? const SizedBox.shrink() : content),
      ]),
    );
  }
}
