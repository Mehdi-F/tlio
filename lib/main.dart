import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'services/api_cache.dart';
import 'services/auth_service.dart';
import 'services/library_service.dart';
import 'services/link_service.dart';
import 'services/book_service.dart';
import 'services/manga_service.dart';
import 'providers/auth_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/library_provider.dart';
import 'providers/readers_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/titles_provider.dart';
import 'screens/login_screen.dart';
import 'screens/home_shell.dart';
import 'shelf/cover.dart';
import 'shelf/launch_intro.dart';
import 'utils/account_name.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  // The spines have their colours from the first frame.
  await CoverColors.restore();
  runApp(const TlioApp());
}

class TlioApp extends StatelessWidget {
  const TlioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => ApiCache()),
        Provider(create: (context) => BookService(cache: context.read<ApiCache>())),
        Provider(create: (context) => MangaService(cache: context.read<ApiCache>())),
        Provider(create: (_) => LibraryService()),
        Provider(create: (_) => LinkService()),
        ChangeNotifierProvider(create: (_) => AuthProvider(AuthService())),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(create: (context) => LibraryProvider(context.read<LibraryService>())),
        ChangeNotifierProvider(create: (context) => ReadersProvider(context.read<LinkService>())),
        ChangeNotifierProvider(
          create: (context) => TitlesProvider(
            context.read<BookService>(),
            context.read<MangaService>(),
            context.read<ApiCache>(),
          ),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          ThemeMode themeMode = ThemeMode.dark;
          if (settings.themeMode == AppThemeMode.light) {
            themeMode = ThemeMode.light;
          } else if (settings.themeMode == AppThemeMode.auto) {
            themeMode = ThemeMode.system;
          }

          return MaterialApp(
            title: 'The Library Is Open',
            theme: buildAppTheme(isDark: false),
            darkTheme: buildAppTheme(isDark: true),
            themeMode: themeMode,
            // Pages without a title bar don't set the colour of the clock and
            // the battery themselves.
            builder: (context, child) => AnnotatedRegion(
              value: (Theme.of(context).brightness == Brightness.dark
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark)
                  .copyWith(
                statusBarColor: Colors.transparent,
                // The wall goes down behind the phone's own buttons too.
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
                systemNavigationBarIconBrightness:
                    Theme.of(context).brightness == Brightness.dark ? Brightness.light : Brightness.dark,
              ),
              child: child!,
            ),
            home: const LaunchIntro(isReady: _isReady, child: AuthGate()),
          );
        },
      ),
    );
  }
}

/// Whether the opening can give way to what is underneath.
bool _isReady(BuildContext context) {
  final auth = context.read<AuthProvider>();
  if (auth.isRestoring) return false;
  return auth.user == null || (context.read<LibraryProvider>().isLoaded && context.read<TitlesProvider>().isReady);
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    // Plain background while the previous session is restored: this used to
    // show the sign-in screen for a moment at every launch.
    if (auth.isRestoring) return const Scaffold();
    final user = auth.user;
    if (user == null) return const LoginScreen();
    return _SignedInSession(
      key: ValueKey(user.uid),
      uid: user.uid,
      displayName: accountName(user),
      photoUrl: user.photoURL,
    );
  }
}

/// Owns what belongs to an account for as long as it is signed in. This used
/// to happen in AuthGate.build, which wrote the profile again on every
/// rebuild and never let go of the library on sign-out.
class _SignedInSession extends StatefulWidget {
  final String uid;
  final String? displayName;
  final String? photoUrl;

  const _SignedInSession({
    super.key,
    required this.uid,
    required this.displayName,
    required this.photoUrl,
  });

  @override
  State<_SignedInSession> createState() => _SignedInSessionState();
}

class _SignedInSessionState extends State<_SignedInSession> {
  late final LibraryProvider _library;
  late final TitlesProvider _titles;
  late final ReadersProvider _readers;

  @override
  void initState() {
    super.initState();
    _library = context.read<LibraryProvider>();
    _titles = context.read<TitlesProvider>();
    _readers = context.read<ReadersProvider>()..watch(widget.uid);
    _library.addListener(_updateTitles);
    _library.watch(widget.uid);
    unawaited(context
        .read<LinkService>()
        .ensureProfile(
          uid: widget.uid,
          displayName: widget.displayName,
          photoUrl: widget.photoUrl,
        )
        .catchError((Object e) => debugPrint('ensureProfile failed: $e')));
  }

  void _updateTitles() => _titles.update(_library.items, loaded: _library.isLoaded);

  @override
  void dispose() {
    _library.removeListener(_updateTitles);
    _library.stop(widget.uid);
    _readers.stop(widget.uid);
    _titles.update(const [], loaded: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const HomeShell();
}
