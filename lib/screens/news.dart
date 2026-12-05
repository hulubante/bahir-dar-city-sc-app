import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../strings.dart';
import '../ui.dart';

String catLabel(Map<String, dynamic> n) =>
    lang.value == 'am' && s(n['category_am']).isNotEmpty ? s(n['category_am']) : s(n['category_label']);

class CategoryChip extends StatelessWidget {
  final String text;
  const CategoryChip(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: sky, borderRadius: BorderRadius.circular(6)),
        child: Text(text.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
      );
}

void openNews(BuildContext context, dynamic id) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => NewsDetail(id: i(id))));

/// Large card with photo on top (featured story / home).
class NewsCardBig extends StatelessWidget {
  final Map<String, dynamic> n;
  const NewsCardBig(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openNews(context, n['id']),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(aspectRatio: 16 / 9, child: NetImage(img(n['image']))),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CategoryChip(catLabel(n)),
                const SizedBox(height: 8),
                Text(s(n['title']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy, height: 1.25)),
                const SizedBox(height: 6),
                Text(newsDate(s(n['date'])), style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ]),
            ),
          ]),
        ),
      );
}

/// Compact row with a thumbnail.
class NewsRow extends StatelessWidget {
  final Map<String, dynamic> n;
  const NewsRow(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openNews(context, n['id']),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NetImage(img(n['thumb']), width: 110, height: 76, radius: BorderRadius.circular(10)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(catLabel(n).toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: sky, letterSpacing: 0.5)),
                const SizedBox(height: 4),
                Text(s(n['title']), maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy, height: 1.25)),
                const SizedBox(height: 4),
                Text(newsDate(s(n['date'])), style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ])),
            ]),
          ),
        ),
      );
}

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});
  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  String cat = '';
  String team = '';
  final List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> cats = [];
  Map<String, dynamic>? featured;
  int total = 0;
  bool loading = true, failed = false, offline = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Map<String, String> _q(int offset) => {
        'a': 'news', 'limit': '20', 'offset': '$offset',
        if (cat.isNotEmpty) 'cat': cat,
        if (team.isNotEmpty) 'team': team,
      };

  Future<void> _load({bool reset = false}) async {
    setState(() { loading = true; failed = false; });
    try {
      final r = await Api.get(_q(reset ? 0 : items.length));
      final d = m(r.data);
      if (!mounted) return;
      setState(() {
        if (reset) items.clear();
        items.addAll(l(d['items']).map((e) => m(e)));
        total = i(d['total']);
        if (reset) {
          featured = d['featured'] == null ? null : m(d['featured']);
          cats = l(d['categories']).map((e) => m(e)).where((c) => i(c['count']) > 0).toList();
        }
        offline = r.offline;
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() { loading = false; failed = items.isEmpty; });
    }
  }

  void _filter({String? c, String? tm}) {
    if (c != null) cat = c;
    if (tm != null) team = tm;
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool on, VoidCallback tap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(label: Text(label), selected: on, onSelected: (_) => tap(),
              selectedColor: navy, labelStyle: TextStyle(color: on ? Colors.white : navy, fontWeight: FontWeight.w600),
              showCheckmark: false, backgroundColor: Colors.white, side: const BorderSide(color: Color(0xFFD8DEEA))),
        );
    final showFeatured = cat.isEmpty && team.isEmpty && featured != null;
    final list = showFeatured ? items.where((n) => s(n['id']) != s(featured!['id'])).toList() : items;
    return Scaffold(
      appBar: AppBar(title: Text(t('news'))),
      body: failed
          ? ErrorView(onRetry: () => _load(reset: true))
          : RefreshIndicator(
              color: sky,
              onRefresh: () => _load(reset: true),
              child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                if (offline) const OfflineBar(),
                SizedBox(
                  height: 54,
                  child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 10, 12, 6), children: [
                    chip(t('all'), cat.isEmpty, () => _filter(c: '')),
                    for (final c in cats)
                      chip(lang.value == 'am' ? s(c['am']) : s(c['label']), cat == s(c['key']), () => _filter(c: s(c['key']))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: Row(children: [
                    chip(t('all'), team.isEmpty, () => _filter(tm: '')),
                    chip(t('men'), team == 'men', () => _filter(tm: 'men')),
                    chip(t('women'), team == 'women', () => _filter(tm: 'women')),
                  ]),
                ),
                if (loading && items.isEmpty)
                  const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator(color: sky))),
                if (!loading && items.isEmpty) const SizedBox(height: 300, child: Empty()),
                if (showFeatured) Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 6), child: NewsCardBig(featured!)),
                for (final n in list) Padding(padding: const EdgeInsets.fromLTRB(12, 5, 12, 5), child: NewsRow(n)),
                if (items.length < total)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: loading
                          ? const CircularProgressIndicator(color: sky)
                          : OutlinedButton(onPressed: () => _load(), child: Text(t('load_more'))),
                    ),
                  ),
              ]),
            ),
    );
  }
}

class NewsDetail extends StatelessWidget {
  final int id;
  const NewsDetail({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('news')),
        actions: [
          IconButton(
            tooltip: t('share'),
            icon: const Icon(Icons.share),
            onPressed: () => launchUrl(Uri.parse('https://t.me/share/url?url=${Uri.encodeComponent('${Api.site}/newsDis/$id')}'),
                mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: Loader(
        query: {'a': 'news_item', 'id': '$id', 'fmt': 'md'},
        builder: (context, d) {
          final n = m(m(d)['item']);
          final gallery = l(n['gallery']).map((e) => m(e)).toList();
          final related = l(m(d)['related']).map((e) => m(e)).toList();
          return ListView(padding: const EdgeInsets.only(bottom: 30), children: [
            if (img(n['image']).isNotEmpty) AspectRatio(aspectRatio: 16 / 9, child: NetImage(img(n['image']))),
            if (s(n['image_caption']).isNotEmpty)
              Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Text(s(n['image_caption']), style: const TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CategoryChip(catLabel(n)),
                const SizedBox(height: 10),
                Text(s(n['title']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy, height: 1.25)),
                const SizedBox(height: 8),
                Text([newsDate(s(n['date'])), if (s(n['author']).isNotEmpty) s(n['author'])].join(' · '),
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 16),
                ...articleBlocks(s(n['body'])),
              ]),
            ),
            if (gallery.isNotEmpty)
              SizedBox(
                height: 130,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: gallery.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (c, k) => GestureDetector(
                    onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => PhotoViewer(photos: gallery, start: k))),
                    child: NetImage(img(gallery[k]['thumb']), width: 180, height: 130, radius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            if (related.isNotEmpty) ...[
              SectionTitle(t('related')),
              for (final r in related) Padding(padding: const EdgeInsets.fromLTRB(12, 5, 12, 5), child: NewsRow(r)),
            ],
          ]);
        },
      ),
    );
  }
}

class PhotoViewer extends StatelessWidget {
  final List<Map<String, dynamic>> photos;
  final int start;
  const PhotoViewer({super.key, required this.photos, required this.start});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black),
        body: PageView.builder(
          controller: PageController(initialPage: start),
          itemCount: photos.length,
          itemBuilder: (_, k) => Column(children: [
            Expanded(child: InteractiveViewer(child: Center(child: NetImage(img(photos[k]['image']), fit: BoxFit.contain)))),
            if (s(photos[k]['caption']).isNotEmpty)
              Padding(padding: const EdgeInsets.all(16), child: Text(s(photos[k]['caption']), style: const TextStyle(color: Colors.white70))),
          ]),
        ),
      );
}


/* ---------- article text: the same simple formatting as the website ----------
   **bold**, "## " sub-heading, "- " bullet list, "> " quote; empty line = new paragraph */
const _bodyStyle = TextStyle(fontSize: 16, height: 1.6, color: Color(0xFF1B2232));

TextSpan _inline(String text, TextStyle base) {
  final parts = text.split('**');
  return TextSpan(style: base, children: [
    for (var k = 0; k < parts.length; k++)
      if (parts[k].isNotEmpty) TextSpan(text: parts[k], style: k.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null),
  ]);
}

List<Widget> articleBlocks(String body) {
  final out = <Widget>[];
  final lines = body.replaceAll('\r', '').split('\n');
  final para = <String>[];
  void flush() {
    if (para.isEmpty) return;
    out.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: SelectableText.rich(_inline(para.join(' '), _bodyStyle))));
    para.clear();
  }

  for (final raw in lines) {
    final ln = raw.trim();
    if (ln.isEmpty) {
      flush();
    } else if (ln.startsWith('#')) {
      flush();
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text.rich(_inline(ln.replaceFirst(RegExp(r'^#+\s*'), ''),
            const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: navy, height: 1.3))),
      ));
    } else if (RegExp(r'^[-*]\s+').hasMatch(ln)) {
      flush();
      out.add(Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 9, right: 10), child: Icon(Icons.circle, size: 7, color: sky)),
          Expanded(child: SelectableText.rich(_inline(ln.replaceFirst(RegExp(r'^[-*]\s+'), ''), _bodyStyle))),
        ]),
      ));
    } else if (ln.startsWith('>')) {
      flush();
      out.add(Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        decoration: const BoxDecoration(color: skyLight, border: Border(left: BorderSide(color: sky, width: 4))),
        child: SelectableText.rich(_inline(ln.replaceFirst(RegExp(r'^>\s?'), ''),
            _bodyStyle.copyWith(fontStyle: FontStyle.italic, color: navy))),
      ));
    } else {
      para.add(ln);
    }
  }
  flush();
  return out;
}
