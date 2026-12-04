import 'package:flutter/material.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';
import 'matches.dart' show SquadSwitch;

const _groups = [['GK', 'goalkeepers'], ['DF', 'defenders'], ['MF', 'midfielders'], ['FW', 'forwards']];

class SquadScreen extends StatefulWidget {
  const SquadScreen({super.key});
  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  String squad = 'men';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('squad')), actions: [SquadSwitch(value: squad, onChanged: (v) => setState(() => squad = v))]),
      body: Loader(
        key: ValueKey(squad),
        query: {'a': 'legacy_player', 'squad': squad},
        builder: (context, d) {
          final ps = l(d).map((e) => m(e)).toList();
          if (ps.isEmpty) return const Empty();
          final other = ps.where((p) => !_groups.any((g) => g[0] == s(p['position']))).toList();
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            for (final g in _groups)
              if (ps.any((p) => s(p['position']) == g[0])) ...[
                SectionTitle(t(g[1])),
                _grid(ps.where((p) => s(p['position']) == g[0]).toList()),
              ],
            if (other.isNotEmpty) ...[const SectionTitle(''), _grid(other)],
          ]);
        },
      ),
    );
  }

  Widget _grid(List<Map<String, dynamic>> ps) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.72),
        itemCount: ps.length,
        itemBuilder: (c, k) => PlayerCard(ps[k]),
      );
}

class PlayerCard extends StatelessWidget {
  final Map<String, dynamic> p;
  const PlayerCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final photo = img(p['pro_img']);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showModalBottomSheet(context: context, showDragHandle: true, builder: (_) => PlayerSheet(p)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sky, navy]))),
              if (photo.isNotEmpty)
                NetImage(photo, fit: BoxFit.cover)
              else
                const Center(child: Icon(Icons.person, size: 72, color: Colors.white54)),
              Positioned(left: 10, top: 6,
                  child: Text(s(p['number']), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black45)]))),
              if (p['u23'] == true)
                Positioned(right: 8, top: 10,
                    child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                        child: Text(t('u23'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: navy)))),
              if (p['captain'] == 1 || p['captain'] == 2)
                Positioned(left: 8, bottom: 8, child: CaptainBadge(p['captain'] as int)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s(p['name']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 2),
              Text('${i(p['gamesPlayed'])} ${t('apps')} · ${i(p['goal'])} ${t('goals')}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class PlayerSheet extends StatelessWidget {
  final Map<String, dynamic> p;
  const PlayerSheet(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, dynamic v) => Expanded(
          child: Column(children: [
            Text(s(v), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy)),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ]),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            CircleAvatar(radius: 34, backgroundColor: skyLight,
                backgroundImage: img(p['pro_img']).isNotEmpty ? NetworkImage(img(p['pro_img'])) : null,
                child: img(p['pro_img']).isEmpty ? const Icon(Icons.person, color: navy, size: 36) : null),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s(p['name']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy)),
              Text([if (s(p['number']).isNotEmpty) '#${s(p['number'])}', s(p['position']), s(p['nationality'])].where((x) => x.isNotEmpty).join(' · '),
                  style: const TextStyle(color: Colors.black54)),
              if (p['captain'] == 1 || p['captain'] == 2)
                Padding(padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [CaptainBadge(p['captain'] as int, size: 22), const SizedBox(width: 6),
                      Text(t(p['captain'] == 1 ? 'captain' : 'captain2'), style: const TextStyle(fontWeight: FontWeight.w700, color: navy))])),
            ])),
          ]),
          const SizedBox(height: 22),
          Row(children: [stat(t('apps'), i(p['gamesPlayed'])), stat(t('minutes'), i(p['seasonTimePlayed'])), stat(t('goals'), i(p['goal']))]),
          const SizedBox(height: 16),
          Row(children: [
            stat(t('assists'), i(p['assists'])),
            stat('🟨', i(p['yellowcard'])),
            stat('🟥', i(p['redcard'])),
          ]),
        ]),
      ),
    );
  }
}

/// Club page: at a glance, staff, league history and records.
class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('club'))),
      body: Loader(
        query: const {'a': 'club'},
        builder: (context, d) {
          final c = m(d);
          final sq = m(c['squad']);
          final staff = l(c['staff']).map((e) => m(e)).where((x) => s(x['squad']) != 'women').toList();
          final hist = l(c['history']).map((e) => m(e)).toList();
          final rec = m(c['records']);
          Widget glance(String v, String label) => Expanded(child: Column(children: [
                Text(v, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]));
          return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
            Container(
              color: navy,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 22),
              child: Column(children: [
                Image.asset('assets/crest_splash.png', height: 90, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                const SizedBox(height: 10),
                Text(s(c['name']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                if (s(c['name_local']).isNotEmpty) Text(s(c['name_local']), style: const TextStyle(color: Colors.white70)),
                if (s(c['competition']).isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text('${s(c['competition'])} · ${s(c['season'])}', textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white60, fontSize: 12))),
                const SizedBox(height: 18),
                Row(children: [
                  glance(s(sq['registered']), 'Players'), glance(s(sq['ethiopian']), 'Ethiopian'),
                  glance(s(sq['foreign']), 'Foreign'), glance(s(sq['u23']), t('u23')),
                ]),
              ]),
            ),
            if (staff.isNotEmpty) ...[
              SectionTitle(t('staff')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Card(child: Column(children: [
                  for (final x in staff)
                    ListTile(
                      leading: CircleAvatar(backgroundColor: skyLight,
                          backgroundImage: img(x['photo']).isNotEmpty ? NetworkImage(img(x['photo'])) : null,
                          child: img(x['photo']).isEmpty
                              ? Text(s(x['name']).split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join(),
                                  style: const TextStyle(color: navy, fontWeight: FontWeight.w800))
                              : null),
                      title: Text(s(x['name']), style: const TextStyle(fontWeight: FontWeight.w700, color: navy)),
                      subtitle: Text(s(x['role'])),
                    ),
                ])),
              ),
            ],
            if (hist.isNotEmpty) ...[
              SectionTitle(t('history')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Card(child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    for (final h in hist)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          SizedBox(width: 70, child: Text('${s(h['season_ec'])} E.C.', style: const TextStyle(fontWeight: FontWeight.w700, color: navy))),
                          Expanded(child: LayoutBuilder(builder: (c, box) {
                            final pts = i(h['pts']);
                            final maxPts = hist.map((x) => i(x['pts'])).fold<int>(1, (a, b) => b > a ? b : a);
                            return Stack(children: [
                              Container(height: 22, width: box.maxWidth * pts / maxPts,
                                  decoration: BoxDecoration(color: h['in_progress'] == true ? sky : navy, borderRadius: BorderRadius.circular(5))),
                              Positioned.fill(child: Padding(padding: const EdgeInsets.only(left: 8),
                                  child: Align(alignment: Alignment.centerLeft,
                                      child: Text('$pts pts', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))))),
                            ]);
                          })),
                          SizedBox(width: 46, child: Text(_ord(i(h['rank'])), textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.w800, color: navy))),
                        ]),
                      ),
                  ]),
                )),
              ),
            ],
            if (rec.isNotEmpty) ...[
              SectionTitle(t('records')),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _Records(rec)),
            ],
          ]);
        },
      ),
    );
  }

  static String _ord(int n) {
    if (n <= 0) return '';
    final s = (n % 100 >= 11 && n % 100 <= 13) ? 'th' : (['th', 'st', 'nd', 'rd'] + List.filled(6, 'th'))[n % 10];
    return '$n$s';
  }
}

class _Records extends StatelessWidget {
  final Map<String, dynamic> rec;
  const _Records(this.rec);

  @override
  Widget build(BuildContext context) {
    final goals = m(rec['goals']);
    final players = m(rec['players']);
    final tiles = <List<String>>[
      if (goals['scored'] != null) [s(goals['scored']), 'Goals scored'],
      if (goals['conceded'] != null) [s(goals['conceded']), 'Goals conceded'],
      if (goals['scored'] != null && goals['conceded'] != null) ['${i(goals['scored']) - i(goals['conceded']) >= 0 ? '+' : ''}${i(goals['scored']) - i(goals['conceded'])}', 'Goal difference'],
      if (goals['scorers'] != null) [s(goals['scorers']), 'Different scorers'],
      if (players['ethiopian_used'] != null) [s(players['ethiopian_used']), 'Ethiopian players used'],
      if (players['foreign_used'] != null) [s(players['foreign_used']), 'Foreign players used'],
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return GridView.count(
      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.9,
      children: [
        for (final x in tiles)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x[0], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy)),
              Text(x[1], style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ]),
          )),
      ],
    );
  }
}

/// Captain armband: "C" for the captain, "C2" for the second captain.
class CaptainBadge extends StatelessWidget {
  const CaptainBadge(this.rank, {super.key, this.size = 28});
  final int rank;
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: t(rank == 1 ? 'captain' : 'captain2'),
        child: Container(
          height: size, constraints: BoxConstraints(minWidth: size), padding: const EdgeInsets.symmetric(horizontal: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFF2C14E), borderRadius: BorderRadius.circular(size / 2),
              border: Border.all(color: Colors.white, width: 2), boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)]),
          child: Text(rank == 1 ? 'C' : 'C2', style: TextStyle(fontSize: size * .46, fontWeight: FontWeight.w900, color: navy)),
        ),
      );
}
