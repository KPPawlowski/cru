/// Aplikacja mobilna do przeglądania Centralnego Rejestru Umów JSFP (CRU).
library;

import 'package:material_ui/material_ui.dart';

import 'models/search_criteria.dart';
import 'screens/saved_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = CruAppState();
  await appState.init();
  runApp(CruMobileApp(appState: appState));
}

class CruMobileApp extends StatelessWidget {
  const CruMobileApp({
    super.key,
    required this.appState,
    this.autoLoadInitialSearch = true,
  });

  final CruAppState appState;
  final bool autoLoadInitialSearch;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0B4F9C),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'CRU Umowy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: AppBarTheme(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colorScheme.surfaceContainerLowest,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        cardTheme: CardThemeData(
          color: colorScheme.surface,
        ),
      ),
      home: CruHomeShell(
        appState: appState,
        autoLoadInitialSearch: autoLoadInitialSearch,
      ),
    );
  }
}

class CruHomeShell extends StatefulWidget {
  const CruHomeShell({
    super.key,
    required this.appState,
    this.autoLoadInitialSearch = true,
  });

  final CruAppState appState;
  final bool autoLoadInitialSearch;

  @override
  State<CruHomeShell> createState() => _CruHomeShellState();
}

class _CruHomeShellState extends State<CruHomeShell> {
  int _currentIndex = 0;
  final GlobalKey<SearchScreenState> _searchKey = GlobalKey<SearchScreenState>();

  void _replaySearch(CruSearchCriteria criteria) {
    setState(() => _currentIndex = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchKey.currentState?.applyCriteriaFromHistory(criteria);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          SearchScreen(
            key: _searchKey,
            appState: widget.appState,
            autoLoadOnInit: widget.autoLoadInitialSearch,
          ),
          SavedScreen(
            appState: widget.appState,
            onReplaySearch: _replaySearch,
          ),
          SettingsScreen(appState: widget.appState),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: widget.appState,
        builder: (context, _) {
          final favCount = widget.appState.favorites.length;
          return NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.search_outlined),
                selectedIcon: Icon(Icons.search_rounded),
                label: 'Szukaj',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: favCount > 0,
                  label: Text('$favCount'),
                  child: const Icon(Icons.bookmarks_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: favCount > 0,
                  label: Text('$favCount'),
                  child: const Icon(Icons.bookmarks_rounded),
                ),
                label: 'Zapisane',
              ),
              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Ustawienia',
              ),
            ],
          );
        },
      ),
    );
  }
}
