import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'push.dart';
import 'screens/home.dart';
import 'screens/matches.dart';
import 'screens/more.dart';
import 'screens/news.dart';
import 'screens/squad.dart';
import 'strings.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: navy, statusBarIconBrightness: Brightness.light));
  await loadLang();
  runApp(const ClubApp());
  Push.init(); // notifications start in the background; the app never waits for them
}

class ClubApp extends StatelessWidget {
  const ClubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, l, _) => MaterialApp(
        key: ValueKey(l),
        title: 'Bahir Dar City SC',
        debugShowCheckedModeBanner: false,
        theme: clubTheme(),
        navigatorKey: Push.navigatorKey,
        scaffoldMessengerKey: Push.messengerKey,
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  void goTab(int k) => setState(() => tab = k);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(goTab: goTab),
      const MatchesScreen(),
      const NewsScreen(),
      const SquadScreen(),
      const MoreScreen(),
    ];
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) goTab(0); },
      child: Scaffold(
        body: IndexedStack(index: tab, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: goTab,
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home, color: navy), label: t('home')),
            NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month, color: navy), label: t('matches')),
            NavigationDestination(icon: const Icon(Icons.newspaper_outlined), selectedIcon: const Icon(Icons.newspaper, color: navy), label: t('news')),
            NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups, color: navy), label: t('squad')),
            NavigationDestination(icon: const Icon(Icons.menu), selectedIcon: const Icon(Icons.menu_open, color: navy), label: t('more')),
          ],
        ),
      ),
    );
  }
}
