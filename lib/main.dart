import 'package:roads/firebase_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pages/map_page.dart';
import 'pages/sign_up_page.dart';
import 'pages/log_in_page.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:roads/l10n/app_localizations.dart';
import 'package:roads/pages/forgot_password_page.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling a background message: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebase();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  FirebaseMessaging messaging = FirebaseMessaging.instance;
  await messaging.requestPermission();
  runApp(const MyApp());
}

const Color themeColor = Color.fromARGB(255, 35, 100, 215);

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Locale? _locale;
  ThemeMode themeMode = ThemeMode.system;

  void setLocale(Locale locale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', locale.languageCode);
    setState(() {
      _locale = locale;
    });
  }

  void setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode.toString());
    setState(() {
      themeMode = mode;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    // Load locale
    String? localeCode = prefs.getString('locale');
    if (localeCode != null) {
      setState(() {
        _locale = Locale(localeCode);
      });
    }
    // Load theme
    String? themeString = prefs.getString('themeMode');
    if (themeString != null) {
      setState(() {
        if (themeString.contains('dark')) {
          themeMode = ThemeMode.dark;
        } else if (themeString.contains('light')) {
          themeMode = ThemeMode.light;
        } else {
          themeMode = ThemeMode.system;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.white,
        cardColor: Colors.grey[100],
        inputDecorationTheme: InputDecorationTheme(
          focusColor: themeColor,
          fillColor: Colors.grey[300],
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith<Color?>((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.selected)) {
              return themeColor;
            }
            return null;
          }),
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.blue,
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.black;
            }
            return Colors.grey;
          }),
        ),
        drawerTheme: DrawerThemeData(backgroundColor: Colors.grey[800]),
        scaffoldBackgroundColor: Colors.grey[800],
        cardColor: Colors.grey[800],
        canvasColor: Colors.grey[900],
        inputDecorationTheme: InputDecorationTheme(
          focusColor: themeColor,
          fillColor: Colors.grey[700],
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith<Color?>((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.selected)) {
              return themeColor; // Use themeColor when checked
            }
            return null; // Default otherwise
          }),
        ),
      ),
      themeMode: themeMode,
      home: LogInPage(
        setLocale: setLocale,
        setThemeMode: setThemeMode,
        themeMode: themeMode,
      ),
      routes: {
        '/mapPage':
            (context) => MapPage(
              setLocale: setLocale,
              setThemeMode: setThemeMode,
              themeMode: themeMode,
            ),
        '/signUpPage':
            (context) => SignUpPage(
              setLocale: setLocale,
              setThemeMode: setThemeMode,
              themeMode: themeMode,
            ),
        '/forgotPasswordPage':
            (context) => ForgotPasswordPage(
              setLocale: setLocale,
              setThemeMode: setThemeMode,
              themeMode: themeMode,
            ),
      },
      title: 'ROADS',
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
