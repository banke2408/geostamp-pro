import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/state.dart';
import 'services/library.dart';
import 'ui/common.dart';
import 'ui/camera.dart';
import 'ui/welcome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final a = AppState(
    await SharedPreferences.getInstance(),
    await Library.open(),
  );
  await a.loadLogo();
  if (a.locked) await a.protect(true);
  runApp(
    ProviderScope(
      overrides: [session.overrideWith((_) => a)],
      child: const App(),
    ),
  );
}

class App extends ConsumerStatefulWidget {
  const App({super.key});
  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final a = ref.read(session);
    if (state == AppLifecycleState.paused &&
        !a.authenticating &&
        (a.private || a.p['lock']) &&
        !a.locked) {
      a.leave(background: true);
    }
  }

  ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: ColorScheme.fromSeed(
        seedColor: blue,
        brightness: b,
      ).copyWith(primary: dark ? sky : const Color(0xff085bda)),
      scaffoldBackgroundColor: dark
          ? const Color(0xff101319)
          : const Color(0xfff6f8fc),
      appBarTheme: AppBarTheme(
        backgroundColor: dark
            ? const Color(0xff101319)
            : const Color(0xfff6f8fc),
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: blue,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      fontFamilyFallback: const ['Devanagari'],
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(session);
    return MaterialApp(
      title: 'GeoStamp Pro',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigator,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: ThemeMode.values[a.p['theme']],
      locale: Locale(a.p['hi'] ? 'hi' : 'en'),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: a.locked
          ? Scaffold(
              body: Center(
                child: FilledButton.icon(
                  onPressed: () async {
                    await a.unlock();
                    if (a.locked && mounted) {
                      notice(
                        navigator.currentContext!,
                        a.t(
                          'Device authentication required',
                          'डिवाइस प्रमाणीकरण आवश्यक है',
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.lock_outline),
                  label: Text(a.t('Unlock GeoStamp Pro', 'GeoStamp Pro खोलें')),
                ),
              ),
            )
          : !a.p['onboard']
          ? const Welcome()
          : CameraScreen(key: ValueKey(a.epoch)),
    );
  }
}
