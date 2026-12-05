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
  'app_version': ['App version', 'የመተግበሪያ ስሪት'],
  'mc_title': ['Match Centre', 'የጨዋታ ማዕከል'],
  'mc_events': ['Events', 'ክስተቶች'],
  'mc_lineups': ['Line-ups', 'አሰላለፍ'],
  'mc_stats': ['Stats', 'ስታቲስቲክስ'],
  'mc_table': ['Table', 'ሰንጠረዥ'],
  'mc_ft': ['Full-time', 'ተጠናቀቀ'],
  'mc_goals': ['Goals', 'ጎሎች'],
  'mc_cards': ['Cards', 'ካርዶች'],
  'mc_subs': ['Substitutions', 'ቅያሪዎች'],
  'mc_commentary': ['Live commentary', 'የቀጥታ ዘገባ'],
  'mc_no_goals': ['No goals yet.', 'እስካሁን ጎል የለም።'],
  'mc_no_cards': ['No cards.', 'ካርድ የለም።'],
  'mc_no_subs': ['No substitutions yet.', 'እስካሁን ቅያሪ የለም።'],
  'mc_og': ['Own goal', 'በራስ ግብ'],
  'mc_pen': ['Penalty', 'ፍጹም ቅጣት ምት'],
  'mc_assist': ['Assist', 'ያቀበለው'],
  'mc_yellow': ['Yellow card', 'ቢጫ ካርድ'],
  'mc_red': ['Red card', 'ቀይ ካርድ'],
  'mc_bench': ['Substitutes', 'ተጠባባቂዎች'],
  'mc_officials': ['Match officials', 'ዳኞች'],
  'mc_referee': ['Referee', 'ዋና ዳኛ'],
  'mc_assistant': ['Assistant referee', 'ረዳት ዳኛ'],
  'mc_fourth': ['Fourth official', 'አራተኛ ዳኛ'],
  'mc_no_lineup': ['The line-up will appear here before kick-off.', 'አሰላለፉ ከጨዋታው በፊት ይታያል።'],
  'mc_no_stats': ['Statistics will appear here during the match.', 'ስታቲስቲክስ በጨዋታው ወቅት ይታያል።'],
  'mc_general': ['General', 'አጠቃላይ'],
  'mc_attack': ['Attack', 'ማጥቃት'],
  'mc_defence': ['Defence', 'መከላከል'],
  'mc_distribution': ['Distribution', 'ኳስ ቅብብል'],
  'mc_discipline': ['Discipline', 'ዲሲፕሊን'],
  'mc_possession': ['Ball possession', 'ኳስ ቁጥጥር'],
  'mc_offsides': ['Offsides', 'ከጨዋታ ውጪ'],
  'mc_corners': ['Corner kicks', 'የማዕዘን ምት'],
  'mc_shots': ['Total shots', 'ጠቅላላ ሙከራ'],
  'mc_on_target': ['Shots on target', 'ኢላማውን የጠበቀ'],
  'mc_off_target': ['Shots off target', 'ኢላማውን የሳተ'],
  'mc_blocked': ['Shots blocked', 'የተመለሰ ሙከራ'],
  'mc_tackles': ['Tackles', 'ታክል'],
  'mc_saves': ['Saves', 'የግብ ጠባቂ ማዳን'],
  'mc_passes': ['Passes', 'ቅብብል'],
  'mc_passes_ok': ['Completed passes', 'የተሳካ ቅብብል'],
  'mc_fouls': ['Fouls', 'ጥፋቶች'],
  'mc_yellow_cards': ['Yellow cards', 'ቢጫ ካርዶች'],
  'mc_red_cards': ['Red cards', 'ቀይ ካርዶች'],
};

String t(String key) {
  final v = _t[key];
  if (v == null) return key;
  return lang.value == 'am' ? v[1] : v[0];
}
