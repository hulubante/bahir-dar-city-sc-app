import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App language: 'en' or 'am'. Saved on the phone.
final ValueNotifier<String> lang = ValueNotifier<String>('en');

Future<void> loadLang() async {
  final p = await SharedPreferences.getInstance();
  lang.value = p.getString('lang') ?? 'en';
}

Future<void> setLang(String v) async {
  lang.value = v;
  final p = await SharedPreferences.getInstance();
  await p.setString('lang', v);
}

const Map<String, List<String>> _t = {
  'home': ['Home', 'መነሻ'],
  'matches': ['Matches', 'ጨዋታዎች'],
  'news': ['News', 'ዜና'],
  'squad': ['Squad', 'ቡድን'],
  'more': ['More', 'ተጨማሪ'],
  'fixtures': ['Fixtures', 'መርሃ ግብር'],
  'results': ['Results', 'ውጤቶች'],
  'table': ['Table', 'ደረጃ'],
  'next_match': ['Next match', 'ቀጣይ ጨዋታ'],
  'last_result': ['Latest result', 'የቅርብ ውጤት'],
  'latest_news': ['Latest news', 'የቅርብ ዜናዎች'],
  'see_all': ['See all', 'ሁሉንም ይመልከቱ'],
  'live': ['LIVE', 'በቀጥታ'],
  'ft': ['FT', 'ተጠናቀቀ'],
  'ht': ['HT', 'እረፍት'],
  'postponed': ['Postponed', 'ተራዝሟል'],
  'round': ['Round', 'ዙር'],
  'offline': ['Offline: showing saved data', 'ከመስመር ውጭ፦ የተቀመጠ መረጃ'],
  'no_connection': ['No internet connection', 'የኢንተርኔት ግንኙነት የለም'],
  'retry': ['Try again', 'እንደገና ይሞክሩ'],
  'nothing': ['Nothing here yet', 'እስካሁን ምንም የለም'],
  'men': ['Men', 'ወንዶች'],
  'women': ['Women', 'ሴቶች'],
  'all': ['All', 'ሁሉም'],
  'goalkeepers': ['Goalkeepers', 'ግብ ጠባቂዎች'],
  'defenders': ['Defenders', 'ተከላካዮች'],
  'midfielders': ['Midfielders', 'አማካዮች'],
  'forwards': ['Forwards', 'አጥቂዎች'],
  'apps': ['Apps', 'ጨዋታ'],
  'goals': ['Goals', 'ጎል'],
  'assists': ['Assists', 'አሲስት'],
  'minutes': ['Minutes', 'ደቂቃ'],
  'cards': ['Cards', 'ካርድ'],
  'staff': ['Coaching staff', 'የአሰልጣኞች ቡድን'],
  'club': ['The Club', 'ክለቡ'],
  'shop': ['Club shop', 'የክለቡ ሱቅ'],
  'membership': ['Membership', 'አባልነት'],
  'visit': ['Visit Bahir Dar', 'ባሕር ዳርን ይጎብኙ'],
  'website': ['Official website', 'ኦፊሴላዊ ድረ-ገጽ'],
  'language': ['Language', 'ቋንቋ'],
  'notifications': ['Notifications', 'ማሳወቂያዎች'],
  'notify_matches': ['Goals and match results', 'ጎሎች እና የጨዋታ ውጤቶች'],
  'notify_news': ['Club news', 'የክለብ ዜና'],
  'history': ['League history', 'የሊግ ታሪክ'],
  'records': ['All-time records', 'የምንጊዜም ሪከርዶች'],
  'pos': ['Pos', 'ደረጃ'],
  'pts': ['Pts', 'ነጥብ'],
  'events': ['Match events', 'የጨዋታ ክስተቶች'],
  'lineup': ['Line-up', 'አሰላለፍ'],
  'starting': ['Starting XI', 'ተሰላፊዎች'],
  'subs': ['Substitutes', 'ተቀያሪዎች'],
  'share': ['Share', 'አጋራ'],
  'related': ['More news', 'ተጨማሪ ዜናዎች'],
  'load_more': ['Load more', 'ተጨማሪ ጫን'],
  'u23': ['U-23', 'ከ23 በታች'],
  'captain': ['Captain', 'አምበል'],
  'captain2': ['2nd captain', 'ምክትል አምበል'],
  'about_app': ['About the app', 'ስለ መተግበሪያው'],
};

String t(String key) {
  final v = _t[key];
  if (v == null) return key;
  return lang.value == 'am' ? v[1] : v[0];
}
