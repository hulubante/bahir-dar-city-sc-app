import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../push.dart';
import '../strings.dart';
import '../ui.dart';
import '../version.dart';
import 'squad.dart' show ClubScreen;
import 'web.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});
  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  bool matches = true, news = true;

  @override
  void initState() {
    super.initState();
    Push.isOn('matches').then((v) { if (mounted) setState(() => matches = v); });
    Push.isOn('news').then((v) { if (mounted) setState(() => news = v); });
  }

  void _web(String title, String path) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => WebScreen(title: title, url: '${Api.site}$path')));

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, VoidCallback onTap) => ListTile(
          leading: CircleAvatar(backgroundColor: skyLight, child: Icon(icon, color: navy, size: 20)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
          trailing: const Icon(Icons.chevron_right, color: Colors.black38),
          onTap: onTap,
        );
    Widget card(List<Widget> children) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12), child: Card(child: Column(children: children)));

    return Scaffold(
      appBar: AppBar(title: Text(t('more'))),
      body: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        const SizedBox(height: 8),
        card([
          if (!playStore) tile(Icons.favorite_border, t('fan_fund'), () => _web(t('fan_fund'), '/support')),
          tile(Icons.badge_outlined, t('my_account'), () => _web(t('my_account'), '/userPage')),
          tile(Icons.person_add_alt, t('sign_up'), () => _web(t('sign_up'), '/signup')),
        ]),
        const SizedBox(height: 10),
        card([
          tile(Icons.shield_outlined, t('club'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClubScreen()))),
          tile(Icons.shopping_bag_outlined, t('shop'), () => _web(t('shop'), '/shop')),
          tile(Icons.card_membership, t('membership'), () => _web(t('membership'), '/membership')),
          tile(Icons.landscape_outlined, t('visit'), () => _web(t('visit'), '/vistbahirdar')),
          tile(Icons.support_agent, t('help'), () => _web(t('help'), '/club?help=1')),
        ]),
        SectionTitle(t('notifications')),
        card([
          SwitchListTile(
            value: matches,
            title: Text(t('notify_matches'), style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
            secondary: const CircleAvatar(backgroundColor: skyLight, child: Icon(Icons.sports_soccer, color: navy, size: 20)),
            onChanged: (v) { setState(() => matches = v); Push.setOn('matches', v); },
          ),
          SwitchListTile(
            value: news,
            title: Text(t('notify_news'), style: const TextStyle(fontWeight: FontWeight.w600, color: navy)),
            secondary: const CircleAvatar(backgroundColor: skyLight, child: Icon(Icons.newspaper, color: navy, size: 20)),
            onChanged: (v) { setState(() => news = v); Push.setOn('news', v); },
          ),
        ]),
        SectionTitle(t('language')),
        card([
          RadioGroup<String>(
            groupValue: lang.value,
            onChanged: (v) { if (v != null) setLang(v); },
            child: Column(children: [
              RadioListTile<String>(value: 'en', title: const Text('English')),
              RadioListTile<String>(value: 'am', title: const Text('አማርኛ')),
            ]),
          ),
        ]),
        SectionTitle(t('about_app')),
        card([
          tile(Icons.public, t('website'), () => launchUrl(Uri.parse(Api.site), mode: LaunchMode.externalApplication)),
          tile(Icons.privacy_tip_outlined, t('privacy'), () => _web(t('privacy'), '/privacy-policy')),
          tile(Icons.person_remove_outlined, t('delete_account'), () => _web(t('delete_account'), '/delete-account')),
          const ListTile(
            title: Text('Bahir Dar City Sport Club', style: TextStyle(fontWeight: FontWeight.w700, color: navy)),
            subtitle: Text('ባሕር ዳር ከተማ ስፖርት ክለብ · Est. 1973 E.C.'),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline, color: navy),
            title: Text(t('app_version')),
            trailing: const Text(appVersion, style: TextStyle(fontWeight: FontWeight.w800, color: navy)),
          ),
        ]),
      ]),
    );
  }
}
