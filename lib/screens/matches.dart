import 'package:flutter/material.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';

import 'match_centre.dart';
export 'match_centre.dart';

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
