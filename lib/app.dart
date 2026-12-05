import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/user_store.dart';
import 'ui/home_screen.dart';
import 'ui/more_screen.dart';
import 'ui/practice_screen.dart';
import 'ui/reader_screen.dart';
import 'ui/search_screen.dart';

class TeelawaApp extends StatelessWidget {
  const TeelawaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<UserStore>();
    final (theme, darkTheme, mode) = switch (store.themeStyle) {
      AppThemeStyle.system => (
          AppTheme.light,
          AppTheme.dark,
          ThemeMode.system,
        ),
      AppThemeStyle.light => (AppTheme.light, AppTheme.light, ThemeMode.light),
      AppThemeStyle.dark => (AppTheme.dark, AppTheme.dark, ThemeMode.dark),
      AppThemeStyle.sepia => (AppTheme.sepia, AppTheme.sepia, ThemeMode.light),
    };

    return MaterialApp(
      title: 'تلاوة',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: theme,
      darkTheme: darkTheme,
      themeMode: mode,
      home: const RootShell(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;
  List<Widget>? _screens;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_screens != null) return;
    final store = context.read<UserStore>();
    _screens = [
      const HomeScreen(),
      ReaderScreen(initialPage: store.lastRead?.page ?? 1),
      const SearchScreen(autofocus: false),
      const PracticeScreen(),
      const MoreScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _screens ??
            const [
              SizedBox.shrink(),
              SizedBox.shrink(),
              SizedBox.shrink(),
              SizedBox.shrink(),
              SizedBox.shrink(),
            ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'المصحف',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'بحث',
          ),
          NavigationDestination(
            icon: Icon(Icons.mic_none_outlined),
            selectedIcon: Icon(Icons.mic_rounded),
            label: 'تلاوة',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz_rounded),
            label: 'المزيد',
          ),
        ],
      ),
    );
  }
}
