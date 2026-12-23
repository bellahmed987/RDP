import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' as fmap;
import 'package:latlong2/latlong.dart' as ll;
import 'package:image_picker/image_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'core/api.dart';

const recoveryQuestions = [
  'What was the name of your first school?',
  'What was the name of your first pet?',
  'What city were you born in?',
  'What is your favorite book?',
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  runApp(const RdpApp());
  unawaited(PushNotifications.initialize());
}

class PushNotifications {
  static final local = FlutterLocalNotificationsPlugin();
  static final Set<String> shownNotificationKeys = {};
  static bool firebaseReady = false;
  static String? setupIssue;

  static Future<void> showLocal({
    required String key,
    required String title,
    required String body,
  }) async {
    if (!shownNotificationKeys.add(key)) return;
    try {
      await local.show(
        id: key.hashCode,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'sharekind_updates',
            'ShareKind updates',
            channelDescription: 'Requests, messages, and pickup updates',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_stat_sharekind',
            color: ShareKindThemeController.instance.selected.primary,
            largeIcon: DrawableResourceAndroidBitmap(
              'sharekind_mark_foreground',
            ),
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not display a ShareKind notification: $error');
    }
  }

  static Future<void> initialize() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_sharekind'),
      );
      await local.initialize(settings: settings);
      const channel = AndroidNotificationChannel(
        'sharekind_updates',
        'ShareKind updates',
        description: 'Requests, messages, and pickup updates',
        importance: Importance.high,
      );
      final androidNotifications = local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidNotifications?.createNotificationChannel(channel);
      await androidNotifications?.requestNotificationsPermission();
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      firebaseReady = true;
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onMessage.listen((message) async {
        final notification = message.notification;
        if (notification == null) return;
        await showLocal(
          key:
              message.data['notificationId']?.toString() ??
              message.messageId ??
              message.hashCode.toString(),
          title: notification.title ?? 'ShareKind',
          body: notification.body ?? 'You have a new update.',
        );
      });
      FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => _uploadToken(token),
      );
    } catch (error) {
      setupIssue = error.toString();
      debugPrint('Firebase push is not configured: $error');
    }
  }

  static Future<void> registerDevice() async {
    if (!firebaseReady) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _uploadToken(token);
    } catch (error) {
      debugPrint('Could not register push token: $error');
    }
  }

  static Future<void> _uploadToken(String token) async {
    if (Api.instance.dio.options.headers['Authorization'] == null) return;
    try {
      await Api.instance.dio.put(
        '/notifications/device-token',
        data: {'token': token},
      );
    } on DioException catch (error) {
      debugPrint('Could not save push token: ${error.message}');
    }
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
}

class ShareKindTheme {
  const ShareKindTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.primary,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.brightness,
  });

  final String id;
  final String name;
  final String description;
  final Color primary;
  final Color secondary;
  final Color background;
  final Color surface;
  final Brightness brightness;

  static const options = <ShareKindTheme>[
    ShareKindTheme(
      id: 'grove',
      name: 'Grove',
      description: 'ShareKind teal, dark and calm',
      primary: Color(0xff55dfb9),
      secondary: Color(0xffffc66d),
      background: Color(0xff0a1715),
      surface: Color(0xff142622),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'meadow',
      name: 'Meadow',
      description: 'Soft sage green on deep forest surfaces',
      primary: Color(0xff83d7ae),
      secondary: Color(0xffe0b36b),
      background: Color(0xff101813),
      surface: Color(0xff1b2820),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'ocean',
      name: 'Ocean',
      description: 'Deep blue with clear aqua accents',
      primary: Color(0xff56c8ff),
      secondary: Color(0xffffc66d),
      background: Color(0xff0b1420),
      surface: Color(0xff142438),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'orchid',
      name: 'Orchid',
      description: 'A rich violet night theme',
      primary: Color(0xffc29aff),
      secondary: Color(0xffffa7c8),
      background: Color(0xff13101d),
      surface: Color(0xff211a2d),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'sunrise',
      name: 'Sunrise',
      description: 'Amber and coral highlights over dark cocoa',
      primary: Color(0xffffc779),
      secondary: Color(0xffff9879),
      background: Color(0xff19130f),
      surface: Color(0xff292018),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'moss',
      name: 'Moss',
      description: 'Forest green with fresh lime accents',
      primary: Color(0xffa8e06d),
      secondary: Color(0xffe6bd72),
      background: Color(0xff0d1510),
      surface: Color(0xff18231a),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'ember',
      name: 'Ember',
      description: 'Warm coral on a deep charcoal canvas',
      primary: Color(0xffff9b78),
      secondary: Color(0xffffcf78),
      background: Color(0xff17110f),
      surface: Color(0xff251a17),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'sapphire',
      name: 'Sapphire',
      description: 'Clear periwinkle blue with midnight surfaces',
      primary: Color(0xff8eaaff),
      secondary: Color(0xff73d9cf),
      background: Color(0xff0d1220),
      surface: Color(0xff191f30),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'berry',
      name: 'Berry',
      description: 'Vivid rose accents with plum shadows',
      primary: Color(0xffff8fbe),
      secondary: Color(0xffc2a1ff),
      background: Color(0xff170f18),
      surface: Color(0xff261925),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'slate',
      name: 'Slate',
      description: 'Muted graphite with a golden highlight',
      primary: Color(0xffe5c56f),
      secondary: Color(0xff9dc8b4),
      background: Color(0xff141512),
      surface: Color(0xff22231e),
      brightness: Brightness.dark,
    ),
    ShareKindTheme(
      id: 'light_grove',
      name: 'Light Grove',
      description: 'Fresh white surfaces with evergreen highlights',
      primary: Color(0xff176f5b),
      secondary: Color(0xff96600e),
      background: Color(0xffeff7f1),
      surface: Color(0xffffffff),
      brightness: Brightness.light,
    ),
    ShareKindTheme(
      id: 'light_sky',
      name: 'Light Sky',
      description: 'Airy blue surfaces with warm terracotta accents',
      primary: Color(0xff335fa9),
      secondary: Color(0xffa14b33),
      background: Color(0xfff2f6fd),
      surface: Color(0xffffffff),
      brightness: Brightness.light,
    ),
  ];

  static ShareKindTheme getById(String? id) => options.firstWhere(
    (theme) => theme.id == id,
    orElse: () => options.first,
  );

  ThemeData build() {
    final dark = brightness == Brightness.dark;
    final outline = dark ? const Color(0xff29383c) : const Color(0xffdce7e0);
    return ThemeData(
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: primary,
            brightness: brightness,
          ).copyWith(
            primary: primary,
            onPrimary: primary.computeLuminance() > .35
                ? const Color(0xff101719)
                : Colors.white,
            secondary: secondary,
            surface: surface,
          ),
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: dark ? const Color(0xffedf5f0) : const Color(0xff15221d),
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: dark ? 0 : 1,
        margin: const EdgeInsets.only(bottom: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: dark ? .18 : .13),
        elevation: 8,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }
}

class ShareKindThemeController extends ChangeNotifier {
  ShareKindThemeController._() {
    _restore();
  }

  static final instance = ShareKindThemeController._();
  static const _storageKey = 'sharekind_theme';
  ShareKindTheme selected = ShareKindTheme.options.first;

  Future<void> _restore() async {
    final saved = await Api.storage.read(key: _storageKey);
    if (saved == null) return;
    selected = ShareKindTheme.getById(saved);
    notifyListeners();
  }

  Future<void> choose(ShareKindTheme theme) async {
    selected = theme;
    notifyListeners();
    await Api.storage.write(key: _storageKey, value: theme.id);
  }
}

class RdpApp extends StatelessWidget {
  const RdpApp({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: ShareKindThemeController.instance,
    builder: (context, _) => MaterialApp(
      title: 'ShareKind',
      debugShowCheckedModeBanner: false,
      theme: ShareKindThemeController.instance.selected.build(),
      home: const Gate(),
    ),
  );
}

Color get _appPrimary => ShareKindThemeController.instance.selected.primary;
Color get _appSecondary => ShareKindThemeController.instance.selected.secondary;
Color get _appBackground =>
    ShareKindThemeController.instance.selected.background;
Color get _appSurface => ShareKindThemeController.instance.selected.surface;
Color get _appMuted =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xffaebdc0)
    : const Color(0xff5d6c65);
Color get _appText =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xffedf5f0)
    : const Color(0xff15221d);
Color get _appOutline =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xff354044)
    : const Color(0xffdce7e0);
Color get _appPrimaryContainer => _appPrimary.withValues(alpha: .15);
Color get _appOnPrimary =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xff101719)
    : Colors.white;
Color get _appSuccess =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xff78d6a1)
    : const Color(0xff24734d);
Color get _appWarning => _appSecondary;
Color get _appError =>
    ShareKindThemeController.instance.selected.brightness == Brightness.dark
    ? const Color(0xffff8794)
    : const Color(0xffb63342);

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  Map<String, dynamic>? user;
  String? sessionNotice;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      await Api.instance.restore();
      user = await Api.instance.me().timeout(const Duration(seconds: 6));
      Api.instance.role = user?['role']?.toString();
      Api.instance.userId = (user?['id'] as num?)?.toInt();
    } on DioException catch (error) {
      if (error.response?.statusCode == 403 && error.response?.data is Map) {
        sessionNotice = error.response?.data['message']?.toString();
      }
      await Api.instance.setToken(null);
    } catch (_) {
      await Api.instance.setToken(null);
    }
    if (mounted) setState(() => loading = false);
  }

  void signedIn(Map<String, dynamic> u) => setState(() {
    user = u;
    Api.instance.role = u['role']?.toString();
    Api.instance.userId = (u['id'] as num?)?.toInt();
  });
  Future<void> signOut() async {
    await Api.instance.setToken(null);
    Api.instance.role = null;
    Api.instance.userId = null;
    setState(() => user = null);
  }

  @override
  Widget build(BuildContext context) => loading
      ? const _StartupScreen()
      : user == null
      ? AuthScreen(onSignedIn: signedIn, sessionNotice: sessionNotice)
      : Home(user: user!, onSignOut: signOut);
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ColoredBox(
      color: _appSurface,
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image(
              image: AssetImage('assets/images/sharekind_logo.png'),
              width: 300,
              height: 226,
              fit: BoxFit.contain,
            ),
            SizedBox(height: 7),
            Text(
              'Sharing resources. Strengthening community.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _appMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AuthGlow extends StatelessWidget {
  const _AuthGlow({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      boxShadow: [BoxShadow(color: color, blurRadius: 110, spreadRadius: 12)],
    ),
  );
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn, this.sessionNotice});
  final ValueChanged<Map<String, dynamic>> onSignedIn;
  final String? sessionNotice;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController(),
      username = TextEditingController(),
      password = TextEditingController(),
      city = TextEditingController();
  final recoveryAnswers = List.generate(4, (_) => TextEditingController());
  String role = 'RECIPIENT';
  bool register = false,
      recoveryStep = false,
      busy = false,
      accountCreated = false,
      passwordVisible = false;
  String? error;

  @override
  void initState() {
    super.initState();
    error = widget.sessionNotice;
  }

  bool validateAccountDetails() {
    final user = username.text.trim();
    if (name.text.trim().isEmpty ||
        user.length < 3 ||
        user.length > 30 ||
        !RegExp(r'^[A-Za-z0-9_]+$').hasMatch(user) ||
        password.text.length < 10) {
      setState(
        () => error = 'Enter your name, a username of 3–30 letters, numbers or underscores, and a password of at least 10 characters.',
      );
      return false;
    }
    return true;
  }

  void continueToRecovery() {
    if (!validateAccountDetails()) return;
    setState(() {
      recoveryStep = true;
      error = null;
    });
  }

  Future<void> submit() async {
    if (register && !recoveryStep) {
      continueToRecovery();
      return;
    }
    if (register && !validateAccountDetails()) return;
    if (register &&
        recoveryAnswers.any((answer) => answer.text.trim().isEmpty)) {
      setState(() => error = 'Please answer all four recovery questions.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (register) {
        await Api.instance.register(
          name.text.trim(),
          username.text.trim(),
          password.text,
          role,
          city.text.trim(),
          recoveryAnswers.map((answer) => answer.text.trim()).toList(),
        );
        await Api.instance.setToken(null);
        if (!mounted) return;
        setState(() {
          register = false;
          recoveryStep = false;
          accountCreated = true;
          error = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Account created successfully. Sign in with your username.',
            ),
          ),
        );
      } else {
        final res = await Api.instance.login(
          username.text.trim(),
          password.text,
        );
        await Api.instance.setToken(res['token']);
        widget.onSignedIn(Map<String, dynamic>.from(res['user']));
      }
    } on DioException catch (e) {
      setState(
        () => error = e.response?.data is Map
            ? e.response!.data['message']?.toString() ?? 'Check your details.'
            : 'Cannot connect to the server. If it is running, rebuild with scripts/build-wifi-apk.ps1 while the phone and PC are on the same Wi-Fi.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _authField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    String? hint,
    TextCapitalization capitalization = TextCapitalization.sentences,
    bool autocorrect = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      obscureText: obscure && !passwordVisible,
      textCapitalization: capitalization,
      autocorrect: autocorrect,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixIcon: obscure
            ? IconButton(
                tooltip: passwordVisible ? 'Hide password' : 'Show password',
                onPressed: () =>
                    setState(() => passwordVisible = !passwordVisible),
                icon: Icon(
                  passwordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              )
            : null,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Positioned(
          top: -125,
          right: -110,
          child: _AuthGlow(size: 310, color: _appPrimary.withValues(alpha: .2)),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 470),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _appSurface,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: _appOutline),
                            ),
                            child: Image.asset(
                              'assets/images/sharekind_mark.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ShareKind',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.3,
                                ),
                              ),
                              Text(
                                'GOOD THINGS, SHARED',
                                style: TextStyle(
                                  fontSize: 9,
                                  letterSpacing: 1.4,
                                  color: _appPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 27),
                      Text(
                        register
                            ? (recoveryStep
                                  ? 'A little security\nfor your account.'
                                  : 'Join your local\nsharing community.')
                            : 'Good things find\ntheir next home.',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.1,
                              height: 1.05,
                            ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        register
                            ? (recoveryStep
                                  ? 'Set recovery answers now, so you can get back in if you forget your password.'
                                  : 'Pass along what you no longer need, or find something useful nearby.')
                            : 'A friendly place to give useful items a second life.',
                        style: TextStyle(color: _appMuted, height: 1.45),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.fromLTRB(19, 20, 19, 16),
                        decoration: BoxDecoration(
                          color: _appSurface,
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: _appOutline),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 28,
                              offset: Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (register) ...[
                              Row(
                                children: [
                                  Text(
                                    recoveryStep
                                        ? 'STEP 2 OF 2'
                                        : 'STEP 1 OF 2',
                                    style: TextStyle(
                                      color: _appPrimary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: LinearProgressIndicator(
                                        value: recoveryStep ? 1 : .5,
                                        minHeight: 5,
                                        backgroundColor: const Color(
                                          0xff293438,
                                        ),
                                        color: _appPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                            ],
                            Text(
                              register
                                  ? (recoveryStep
                                        ? 'Account recovery'
                                        : 'Create your account')
                                  : 'Welcome back',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              register
                                  ? (recoveryStep
                                        ? 'Your answers stay private.'
                                        : 'It only takes a minute to get started.')
                                  : 'Sign in to continue sharing.',
                              style: TextStyle(color: _appMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 18),
                            if (accountCreated) ...[
                              Container(
                                padding: const EdgeInsets.all(13),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: _appPrimaryContainer,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _appOutline),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: _appPrimary,
                                    ),
                                    SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        'Account created. Sign in with your username.',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (register && !recoveryStep) ...[
                              _authField(
                                controller: name,
                                label: 'Your name',
                                icon: Icons.person_outline_rounded,
                              ),
                              _authField(
                                controller: username,
                                label: 'Username',
                                hint: '3–30 letters, numbers or _',
                                icon: Icons.alternate_email_rounded,
                                capitalization: TextCapitalization.none,
                                autocorrect: false,
                              ),
                              _authField(
                                controller: city,
                                label: 'City',
                                icon: Icons.location_city_outlined,
                              ),
                              Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'I want to',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _appMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: _roleChoice(
                                      'RECIPIENT',
                                      'Recipient',
                                      Icons.search_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _roleChoice(
                                      'DONOR',
                                      'Donor',
                                      Icons.volunteer_activism_outlined,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _authField(
                                controller: password,
                                label: 'Password',
                                hint: 'At least 10 characters',
                                icon: Icons.lock_outline_rounded,
                                obscure: true,
                                capitalization: TextCapitalization.none,
                                autocorrect: false,
                              ),
                            ] else if (register) ...[
                              for (var i = 0; i < recoveryQuestions.length; i++)
                                _authField(
                                  controller: recoveryAnswers[i],
                                  label: recoveryQuestions[i],
                                  icon: Icons.shield_outlined,
                                ),
                            ] else ...[
                              _authField(
                                controller: username,
                                label: 'Username',
                                icon: Icons.alternate_email_rounded,
                                capitalization: TextCapitalization.none,
                                autocorrect: false,
                              ),
                              _authField(
                                controller: password,
                                label: 'Password',
                                icon: Icons.lock_outline_rounded,
                                obscure: true,
                                capitalization: TextCapitalization.none,
                                autocorrect: false,
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () => Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PasswordRecoveryPage(),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.lock_reset_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Forgot password?'),
                                ),
                              ),
                            ],
                            if (error != null) ...[
                              Container(
                                padding: const EdgeInsets.all(13),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: _appError.withValues(alpha: .14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _appError.withValues(alpha: .55),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 19,
                                      color: _appError,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        error!,
                                        style: TextStyle(
                                          color: _appError,
                                          fontSize: 13,
                                          height: 1.35,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            SizedBox(
                              height: 54,
                              child: FilledButton.icon(
                                onPressed: busy
                                    ? null
                                    : (register && !recoveryStep
                                          ? continueToRecovery
                                          : submit),
                                icon: busy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        register && !recoveryStep
                                            ? Icons.arrow_forward_rounded
                                            : register
                                            ? Icons.check_rounded
                                            : Icons.login_rounded,
                                      ),
                                label: Text(
                                  busy
                                      ? 'Please wait…'
                                      : register && !recoveryStep
                                      ? 'Continue'
                                      : register
                                      ? 'Create account'
                                      : 'Log in',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Center(
                              child: TextButton(
                                onPressed: () => setState(() {
                                  if (register && recoveryStep) {
                                    recoveryStep = false;
                                  } else {
                                    register = !register;
                                    recoveryStep = false;
                                  }
                                  error = null;
                                }),
                                child: Text(
                                  register
                                      ? (recoveryStep
                                            ? 'Back to account details'
                                            : 'Already have an account? Sign in')
                                      : 'New to ShareKind? Create an account',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.handshake_outlined,
                            size: 16,
                            color: _appPrimary,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Give useful things another life.',
                            style: TextStyle(color: _appMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _roleChoice(String value, String label, IconData icon) {
    final selected = role == value;
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => setState(() => role = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _appPrimaryContainer : _appSurface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: selected ? _appPrimary : _appOutline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: selected ? _appPrimary : _appMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? _appOnPrimary : _appMuted,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 16, color: _appPrimary),
          ],
        ),
      ),
    );
  }
}

class AppCallSignal {
  const AppCallSignal({required this.conversationId, required this.data});
  final int conversationId;
  final Map<String, dynamic> data;
}

class AppCallSignaling {
  AppCallSignaling._();
  static final instance = AppCallSignaling._();
  final signals = StreamController<AppCallSignal>.broadcast();
  final conversations = <int, Map<String, dynamic>>{};
  final _pendingSignals = <int, List<Map<String, dynamic>>>{};
  final _openChatStack = <int>[];
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _socketSubscription;
  Timer? _refreshTimer;
  Timer? _retryTimer;
  Timer? _handshakeTimer;
  bool _connected = false;
  bool _connecting = false;
  bool _stopped = true;

  int? get activeConversationId =>
      _openChatStack.isEmpty ? null : _openChatStack.last;

  Future<void> start() async {
    _stopped = false;
    await refreshConversations();
    _refreshTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshConversations(),
    );
    await _connect();
  }

  Future<void> refreshConversations() async {
    try {
      final response = await Api.instance.dio.get('/conversations');
      for (final raw in (response.data as List)) {
        final conversation = Map<String, dynamic>.from(raw as Map);
        final id = (conversation['id'] as num?)?.toInt();
        if (id == null) continue;
        conversations[id] = conversation;
      }
    } on DioException {
      // Retry on the next timer tick or when the app resumes.
    }
  }

  void watchConversation(Map<String, dynamic> conversation) {
    final id = (conversation['id'] as num?)?.toInt();
    if (id == null) return;
    conversations[id] = conversation;
  }

  void setChatOpen(int conversationId) {
    _openChatStack.remove(conversationId);
    _openChatStack.add(conversationId);
  }

  void setChatClosed(int conversationId) {
    _openChatStack.remove(conversationId);
  }

  List<Map<String, dynamic>> takePendingSignals(int conversationId) =>
      _pendingSignals.remove(conversationId) ?? const [];

  Future<void> _connect() async {
    if (_stopped ||
        _connecting ||
        _connected ||
        Api.instance.dio.options.headers['Authorization'] == null) {
      return;
    }
    _connecting = true;
    try {
      final base = Uri.parse(Api.instance.dio.options.baseUrl);
      final uri = base.replace(
        scheme: base.scheme == 'https' ? 'wss' : 'ws',
        path: '/ws',
        query: null,
      );
      final socket = WebSocketChannel.connect(uri);
      _channel = socket;
      await socket.ready;
      final auth =
          Api.instance.dio.options.headers['Authorization']?.toString() ?? '';
      socket.sink.add(
        'CONNECT\naccept-version:1.2\nhost:${uri.host}\nAuthorization:$auth\n\n\u0000',
      );
      _socketSubscription = socket.stream.listen(
        (frame) {
          final text = frame.toString();
          if (text.startsWith('CONNECTED')) {
            _connecting = false;
            _connected = true;
            _handshakeTimer?.cancel();
            _handshakeTimer = null;
            _retryTimer?.cancel();
            _channel?.sink.add(
              'SUBSCRIBE\nid:app-calls\ndestination:/user/queue/calls\nack:auto\n\n\u0000',
            );
          } else if (text.startsWith('MESSAGE')) {
            _receive(text);
          } else if (text.startsWith('ERROR')) {
            _scheduleReconnect();
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
      );
      _handshakeTimer = Timer(const Duration(seconds: 12), () {
        if (_connecting) _scheduleReconnect();
      });
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _receive(String frame) {
    final separator = frame.indexOf('\n\n');
    if (separator < 0) return;
    try {
      final data = Map<String, dynamic>.from(
        jsonDecode(
          frame.substring(separator + 2).replaceAll('\u0000', '').trim(),
        ) as Map,
      );
      if (data['event'] != 'call') return;
      final conversationId = (data['conversationId'] as num?)?.toInt();
      if (conversationId == null) return;
      if (activeConversationId != conversationId) {
        _pendingSignals.putIfAbsent(conversationId, () => []).add(data);
      }
      signals.add(AppCallSignal(conversationId: conversationId, data: data));
    } catch (_) {}
  }

  void _scheduleReconnect() {
    if (_stopped) return;
    _connected = false;
    _connecting = false;
    _handshakeTimer?.cancel();
    _handshakeTimer = null;
    _socketSubscription?.cancel();
    _channel?.sink.close();
    _channel = null;
    _retryTimer ??= Timer(const Duration(seconds: 5), () {
      _retryTimer = null;
      _connect();
    });
  }

  void stop() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _handshakeTimer?.cancel();
    _handshakeTimer = null;
    _stopped = true;
    _socketSubscription?.cancel();
    _socketSubscription = null;
    _channel?.sink.close();
    _channel = null;
    _connected = false;
    _connecting = false;
    _openChatStack.clear();
    _pendingSignals.clear();
    conversations.clear();
  }
}

enum _HomeMenuAction { appearance, changePassword, recovery, signOut }

class Home extends StatefulWidget {
  const Home({super.key, required this.user, required this.onSignOut});
  final Map<String, dynamic> user;
  final Future<void> Function() onSignOut;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int index = 0;
  String? adminRoleFilter;
  int unreadNotifications = 0;
  int? latestNotificationId;
  bool notificationBaselineReady = false;
  bool checkingNotifications = false;
  Timer? notificationTimer;
  StreamSubscription<AppCallSignal>? callSignalsSubscription;
  final Set<int> openingIncomingCalls = {};
  final myDonationsKey = GlobalKey<_DonationListState>();

  @override
  void initState() {
    super.initState();
    PushNotifications.registerDevice();
    callSignalsSubscription = AppCallSignaling.instance.signals.stream.listen(
      _openIncomingCall,
    );
    unawaited(AppCallSignaling.instance.start());
    WidgetsBinding.instance.addObserver(this);
    _refreshNotifications(notifyNew: false);
    notificationTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _refreshNotifications(),
    );
  }

  @override
  void dispose() {
    notificationTimer?.cancel();
    callSignalsSubscription?.cancel();
    AppCallSignaling.instance.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openIncomingCall(AppCallSignal event) {
    if (event.data['signalType'] != 'offer' ||
        (event.data['senderId'] as num?)?.toInt() == Api.instance.userId ||
        AppCallSignaling.instance.activeConversationId ==
            event.conversationId ||
        !openingIncomingCalls.add(event.conversationId)) {
      return;
    }
    unawaited(_openIncomingConversation(event.conversationId));
  }

  Future<void> _openIncomingConversation(int conversationId) async {
    var conversation = AppCallSignaling.instance.conversations[conversationId];
    if (conversation == null) {
      await AppCallSignaling.instance.refreshConversations();
      conversation = AppCallSignaling.instance.conversations[conversationId];
    }
    if (!mounted || conversation == null) {
      openingIncomingCalls.remove(conversationId);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ChatPage(conversation: conversation!)),
    );
    openingIncomingCalls.remove(conversationId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNotifications(notifyNew: !PushNotifications.firebaseReady);
      unawaited(AppCallSignaling.instance.start());
    }
  }

  Future<void> _refreshNotifications({bool notifyNew = true}) async {
    if (checkingNotifications) return;
    checkingNotifications = true;
    try {
      final result = await Api.instance.dio.get('/notifications');
      final rows = (result.data as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      final newIds = rows
          .map((row) => row['id'])
          .whereType<num>()
          .map((id) => id.toInt())
          .toList();
      final latest = newIds.isEmpty
          ? null
          : newIds.reduce((a, b) => a > b ? a : b);
      final unread = rows.where((row) => row['read'] != true).length;
      final shouldAnnounce =
          notifyNew &&
          notificationBaselineReady &&
          latest != null &&
          (latestNotificationId == null || latest > latestNotificationId!);
      if (mounted) {
        setState(() => unreadNotifications = unread);
        if (shouldAnnounce) {
          final incoming = rows.where(
            (row) => (row['id'] as num?)?.toInt() == latest,
          );
          if (incoming.isNotEmpty) {
            final row = incoming.first;
            unawaited(
              PushNotifications.showLocal(
                key: row['id'].toString(),
                title: row['title']?.toString() ?? 'ShareKind',
                body: row['body']?.toString() ?? 'You have a new update.',
              ),
            );
          }
        }
      }
      if (latest != null &&
          (latestNotificationId == null || latest > latestNotificationId!)) {
        latestNotificationId = latest;
      }
      notificationBaselineReady = true;
    } on DioException {
      // The notification inbox stays available when the server reconnects.
    } finally {
      checkingNotifications = false;
    }
  }

  void _selectMenuAction(_HomeMenuAction action) {
    switch (action) {
      case _HomeMenuAction.appearance:
        unawaited(
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const ThemeOptionsPage()),
          ),
        );
        break;
      case _HomeMenuAction.changePassword:
        unawaited(
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (_) => const ChangePasswordPage()),
          ),
        );
        break;
      case _HomeMenuAction.recovery:
        unawaited(
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const SecurityQuestionsSetupPage(),
            ),
          ),
        );
        break;
      case _HomeMenuAction.signOut:
        unawaited(widget.onSignOut());
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.user['role'];
    final donor = role == 'DONOR', admin = role == 'ADMIN';
    final labels = admin
        ? ['Overview', 'Accounts', 'Listings', 'Reports']
        : donor
        ? ['Donations', 'Requests', 'Messages', 'Profile']
        : ['Explore', 'My requests', 'Messages', 'Profile'];
    final pages = admin
        ? [
            AdminPage(
              onNavigate: (destination, roleFilter) => setState(() {
                index = destination;
                adminRoleFilter = roleFilter;
              }),
            ),
            UsersPage(
              key: ValueKey(adminRoleFilter),
              roleFilter: adminRoleFilter,
            ),
            const AdminDonationsPage(),
            const AdminReportsPage(),
          ]
        : donor
        ? [
            DonationList(mine: true, key: myDonationsKey),
            const RequestList(incoming: true),
            const ConversationsPage(),
            ProfilePage(user: widget.user),
          ]
        : [
            const DonationList(mine: false),
            const RequestList(incoming: false),
            const ConversationsPage(),
            ProfilePage(user: widget.user),
          ];
    final icons = admin
        ? [
            Icons.dashboard_rounded,
            Icons.groups_2_rounded,
            Icons.inventory_2_rounded,
            Icons.flag_rounded,
          ]
        : donor
        ? [Icons.inventory_2, Icons.inbox, Icons.forum_outlined, Icons.person]
        : [Icons.explore, Icons.inbox, Icons.forum_outlined, Icons.person];
    final navIndexes = List<int>.generate(labels.length, (i) => i);
    return Scaffold(
      appBar: AppBar(
        leading: null,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _appSurface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _appOutline),
              ),
              child: Image.asset(
                'assets/images/sharekind_mark.png',
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ShareKind',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  labels[index],
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: unreadNotifications == 0
                ? 'Notifications'
                : '$unreadNotifications unread notifications',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsPage()),
              );
              _refreshNotifications(notifyNew: false);
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined),
                if (unreadNotifications > 0)
                  Positioned(
                    right: -7,
                    top: -5,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        unreadNotifications > 99
                            ? '99+'
                            : '$unreadNotifications',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'ShareKind help',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChatbotPage()),
            ),
            icon: const Icon(Icons.smart_toy_rounded),
          ),
          PopupMenuButton<_HomeMenuAction>(
            tooltip: 'More options',
            icon: const Icon(Icons.menu_rounded),
            onSelected: _selectMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _HomeMenuAction.appearance,
                child: ListTile(
                  leading: Icon(Icons.palette_outlined),
                  title: Text('App appearance'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: _HomeMenuAction.changePassword,
                child: ListTile(
                  leading: Icon(Icons.lock_reset_outlined),
                  title: Text('Change password'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: _HomeMenuAction.recovery,
                child: ListTile(
                  leading: Icon(Icons.help_outline_rounded),
                  title: Text('Recovery questions'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _HomeMenuAction.signOut,
                child: ListTile(
                  leading: Icon(
                    Icons.logout_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Log out',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navIndexes
            .indexOf(index)
            .clamp(0, navIndexes.length - 1)
            .toInt(),
        onDestinationSelected: (i) => setState(() {
          index = navIndexes[i];
          if (admin && index == 1) adminRoleFilter = null;
        }),
        destinations: navIndexes
            .map(
              (i) =>
                  NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
            )
            .toList(),
      ),
    );
  }
}

class DonationList extends StatefulWidget {
  const DonationList({super.key, required this.mine});
  final bool mine;
  @override
  State<DonationList> createState() => _DonationListState();
}

class _DonationListState extends State<DonationList> {
  final search = TextEditingController();
  Timer? searchDebounce;
  String? category;
  double? nearbyLatitude, nearbyLongitude;
  double nearbyRadius = 5;
  bool mapView = false;
  late Future<dynamic> future;
  static const cats = [
    'FOOD',
    'CLOTHING',
    'ELECTRONICS',
    'BOOKS',
    'FURNITURE',
    'TOYS',
    'HOUSEHOLD',
    'OTHER',
  ];
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async {
    final r = widget.mine
        ? await Api.instance.dio.get('/donations/mine')
        : nearbyLatitude != null && nearbyLongitude != null
        ? await Api.instance.dio.get(
            '/donations/nearby',
            queryParameters: {
              'latitude': nearbyLatitude,
              'longitude': nearbyLongitude,
              'radiusKm': nearbyRadius,
              if (category != null) 'category': category,
            },
          )
        : await Api.instance.dio.get(
            '/donations',
            queryParameters: {
              if (search.text.isNotEmpty) 'q': search.text,
              if (category != null) 'category': category,
            },
          );
    final data = r.data;
    if (widget.mine || Api.instance.role != 'RECIPIENT') return data;

    final myRequests = await Api.instance.dio.get('/requests/mine');
    final requestedIds = <int>{
      for (final request in (myRequests.data as List))
        if (request is Map && request['donationId'] is num)
          (request['donationId'] as num).toInt(),
    };
    Map<String, dynamic> withRequestState(dynamic value) {
      final donation = Map<String, dynamic>.from(value as Map);
      donation['_requestedByCurrentUser'] = requestedIds.contains(
        (donation['id'] as num?)?.toInt(),
      );
      return donation;
    }

    if (data is List) return data.map(withRequestState).toList();
    if (data is Map && data['items'] is List) {
      return {
        ...Map<String, dynamic>.from(data),
        'items': (data['items'] as List).map(withRequestState).toList(),
      };
    }
    return data;
  }

  void refresh() {
    if (!mounted) return;
    setState(() => future = load());
  }

  void searchChanged(String _) {
    searchDebounce?.cancel();
    searchDebounce = Timer(const Duration(milliseconds: 420), refresh);
  }

  @override
  void dispose() {
    searchDebounce?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> chooseNearby() async {
    ll.LatLng? selected = nearbyLatitude != null && nearbyLongitude != null
        ? ll.LatLng(nearbyLatitude!, nearbyLongitude!)
        : null;
    if (!MapTilerMap.enabled) {
      snack(
        context,
        'Configure MAPTILER_API_KEY in mobile/maptiler.env.json to choose a nearby location.',
      );
      return;
    }
    final location = await showDialog<PickedLocation>(
      context: context,
      builder: (_) => MapLocationPicker(initialLocation: selected),
    );
    if (!mounted || location == null) return;
    selected = location.point;
    final radius = TextEditingController(text: nearbyRadius.toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nearby resources'),
        content: TextField(
          controller: radius,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Radius in km (up to 100)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Find nearby'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final parsedRadius = double.tryParse(radius.text);
    if (parsedRadius == null || parsedRadius <= 0 || parsedRadius > 100) {
      snack(context, 'Enter a radius greater than 0 and up to 100 km.');
      return;
    }
    setState(() {
      nearbyLatitude = selected!.latitude;
      nearbyLongitude = selected.longitude;
      nearbyRadius = parsedRadius;
      future = load();
    });
  }

  Widget _categoryChip(String label, String? value) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: category == value,
      onSelected: (_) {
        setState(() => category = value);
        refresh();
      },
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: category == value ? _appOnPrimary : _appMuted,
      ),
      backgroundColor: _appSurface,
      selectedColor: _appPrimary,
      side: BorderSide(color: category == value ? _appPrimary : _appOutline),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );

  Widget _viewToggle(String label, IconData icon, bool selected) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: () => setState(() => mapView = label == 'Map'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _appPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? _appOnPrimary : _appMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? _appOnPrimary : _appMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!widget.mine)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nearbyLatitude == null
                    ? 'Find a little good nearby.'
                    : 'Good things near your pin.',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.4),
              ),
              const SizedBox(height: 3),
              Text(
                nearbyLatitude == null
                    ? 'Explore useful things shared by your community.'
                    : 'Showing items within ${nearbyRadius.toStringAsFixed(0)} km of your selected area.',
                style: TextStyle(color: _appMuted),
              ),
            ],
          ),
        ),
      if (!widget.mine)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: search,
                onChanged: searchChanged,
                onSubmitted: (_) => refresh(),
                decoration: InputDecoration(
                  hintText: 'Search baby gear, food, furniture…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    onPressed: refresh,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _categoryChip('All', null),
                    ...cats.map((x) => _categoryChip(pretty(x), x)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: _appSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _appOutline),
                      ),
                      child: Row(
                        children: [
                          _viewToggle(
                            'List',
                            Icons.view_list_rounded,
                            !mapView,
                          ),
                          _viewToggle('Map', Icons.map_outlined, mapView),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: nearbyLatitude == null
                        ? chooseNearby
                        : () {
                            setState(() {
                              nearbyLatitude = null;
                              nearbyLongitude = null;
                              future = load();
                            });
                          },
                    icon: Icon(
                      nearbyLatitude == null
                          ? Icons.near_me_outlined
                          : Icons.close_rounded,
                    ),
                    label: Text(nearbyLatitude == null ? 'Near me' : 'Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
      Expanded(
        child: FutureBuilder<dynamic>(
          future: future,
          builder: (c, s) {
            if (s.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) return ErrorPane(onRetry: refresh);
            final data = s.data;
            final List items =
                (data is List ? data : (data is Map ? data['items'] ?? [] : []))
                    .where(
                      (x) =>
                          !widget.mine ||
                          (x is Map && x['status'] != 'CANCELLED'),
                    )
                    .where((x) {
                      if (widget.mine ||
                          nearbyLatitude == null ||
                          search.text.trim().isEmpty ||
                          x is! Map)
                        return true;
                      final query = search.text.trim().toLowerCase();
                      final searchable = [
                        x['title'],
                        x['description'],
                        x['category'],
                        x['city'],
                      ].whereType<Object>().join(' ').toLowerCase();
                      return searchable.contains(query);
                    })
                    .toList();
            if (items.isEmpty) {
              if (widget.mine) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 380),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: _appSurface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _appOutline),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: _appPrimaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.volunteer_activism_rounded,
                              size: 32,
                              color: _appPrimary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No listings yet',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Give a useful item a new home by creating your first listing.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _appMuted),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => DonationForm(onSaved: refresh),
                              ),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create first listing'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return EmptyPane(
                title: 'No resources found',
                subtitle: 'Try another search.',
              );
            }
            if (mapView) {
              if (!MapTilerMap.enabled) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.map_outlined, size: 36, color: _appPrimary),
                      const SizedBox(height: 10),
                      const Text('Map view needs its map key.'),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => setState(() => mapView = false),
                        icon: const Icon(Icons.view_list_rounded),
                        label: const Text('Back to list'),
                      ),
                    ],
                  ),
                );
              }
              final points = items
                  .where(
                    (x) =>
                        x is Map &&
                        x['latitude'] != null &&
                        x['longitude'] != null,
                  )
                  .toList();
              if (points.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_off_outlined,
                        size: 36,
                        color: _appPrimary,
                      ),
                      const SizedBox(height: 10),
                      const Text('No listings with a pickup pin yet.'),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => setState(() => mapView = false),
                        icon: const Icon(Icons.view_list_rounded),
                        label: const Text('Back to list'),
                      ),
                    ],
                  ),
                );
              }
              return DonationBrowseMap(
                items: points.cast<Map<String, dynamic>>(),
                onShowList: () => setState(() => mapView = false),
              );
            }
            return RefreshIndicator(
              onRefresh: () async => refresh(),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (widget.mine)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your listings',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Manage what you’ve shared.',
                                  style: TextStyle(color: _appMuted),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => showDialog(
                              context: context,
                              builder: (_) => DonationForm(onSaved: refresh),
                            ),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                  ...items.map(
                    (x) => DonationCard(
                      item: Map<String, dynamic>.from(x),
                      isOwner: widget.mine,
                      onChanged: refresh,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final available = status == 'AVAILABLE';
    final reserved = status == 'RESERVED';
    final background = available
        ? _appPrimaryContainer
        : reserved
        ? _appWarning.withValues(alpha: .16)
        : _appSurface;
    final foreground = available
        ? _appPrimary
        : reserved
        ? _appWarning
        : _appMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        pretty(status),
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

Widget _requestStatusBadge(String status) {
  final color = switch (status) {
    'ACCEPTED' => _appPrimary,
    'COMPLETED' => _appSuccess,
    'PENDING' => _appWarning,
    'REJECTED' || 'CANCELLED' => _appError,
    _ => _appMuted,
  };
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: .28)),
    ),
    child: Text(
      pretty(status),
      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
    ),
  );
}

class DonationCard extends StatefulWidget {
  const DonationCard({
    super.key,
    required this.item,
    this.isOwner = false,
    this.onChanged,
    this.showDetails = false,
  });
  final Map<String, dynamic> item;
  final bool isOwner;
  final VoidCallback? onChanged;
  final bool showDetails;
  @override
  State<DonationCard> createState() => _DonationCardState();
}

class _DonationCardState extends State<DonationCard> {
  int photoIndex = 0;
  final PageController photoController = PageController();
  Map<String, dynamic> get item => widget.item;

  @override
  void dispose() {
    photoController.dispose();
    super.dispose();
  }

  Future<void> _openDetails() async {
    if (widget.showDetails) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DonationDetailsPage(
          item: item,
          isOwner: widget.isOwner,
          onChanged: widget.onChanged,
        ),
      ),
    );
  }

  Future<void> _openPhotoViewer() async {
    final photos = (item['imageUrls'] as List? ?? [])
        .whereType<String>()
        .toList();
    if (photos.isEmpty) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            ListingPhotoViewer(photos: photos, initialIndex: photoIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = (item['imageUrls'] as List? ?? [])
        .whereType<String>()
        .toList();
    final baseUri = Uri.parse(Api.instance.dio.options.baseUrl);
    final status = item['status']?.toString() ?? 'AVAILABLE';
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: widget.showDetails ? null : _openDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: widget.showDetails ? 310 : 188,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photos.isNotEmpty)
                    PageView.builder(
                      controller: photoController,
                      itemCount: photos.length,
                      onPageChanged: (index) =>
                          setState(() => photoIndex = index),
                      itemBuilder: (_, index) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _openPhotoViewer,
                        child: Image.network(
                          baseUri.resolve(photos[index]).toString(),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _photoPlaceholder(),
                        ),
                      ),
                    )
                  else
                    _photoPlaceholder(),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black26,
                          Colors.transparent,
                          Colors.black54,
                        ],
                        stops: [0, .48, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 14,
                    child: _StatusPill(status: status),
                  ),
                  if (photos.length > 1)
                    Positioned(
                      right: 14,
                      top: 17,
                      child: _imageCountPill(photoIndex + 1, photos.length),
                    ),
                  if (photos.length > 1) ...[
                    Positioned(
                      left: 8,
                      top: 0,
                      bottom: 0,
                      child: _photoArrow(
                        icon: Icons.chevron_left_rounded,
                        onPressed: () => photoController.previousPage(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 0,
                      bottom: 0,
                      child: _photoArrow(
                        icon: Icons.chevron_right_rounded,
                        onPressed: () => photoController.nextPage(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
                  ],
                  if (photos.length > 1)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 9,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          photos.length.clamp(0, 6),
                          (i) => Container(
                            width: i == photoIndex ? 18 : 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i == photoIndex
                                  ? _appPrimary
                                  : Colors.white70,
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item['title'] ?? 'Donation',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                        ),
                      ),
                      if (widget.isOwner)
                        PopupMenuButton<String>(
                          tooltip: 'Listing options',
                          onSelected: (choice) => choice == 'edit'
                              ? edit(context)
                              : delete(context),
                          itemBuilder: (_) => [
                            if (status == 'AVAILABLE')
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit listing'),
                              ),
                            if (status != 'PICKED_UP' && status != 'CANCELLED')
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete listing'),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _detailPill(
                        Icons.category_outlined,
                        pretty(item['category'] ?? 'Item'),
                      ),
                      _detailPill(
                        Icons.inventory_2_outlined,
                        '${item['availableQuantity'] ?? item['quantity'] ?? 1} available',
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  Text(
                    item['description'] ?? '',
                    maxLines: widget.showDetails ? null : 3,
                    overflow: widget.showDetails ? null : TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: _appMuted, height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => viewDonor(context),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: _appPrimaryContainer,
                          child: Text(
                            (item['donorName']?.toString().isNotEmpty ?? false)
                                ? item['donorName']
                                      .toString()
                                      .substring(0, 1)
                                      .toUpperCase()
                                : 'S',
                            style: TextStyle(
                              color: _appPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['donorName'] ?? 'Community donor',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                item['city'] ??
                                    item['donorCity'] ??
                                    item['pickupAddress'] ??
                                    'Location not set',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _appMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (item['latitude'] != null &&
                            item['longitude'] != null)
                          IconButton(
                            tooltip: 'View pickup map',
                            onPressed: () => showDialog(
                              context: context,
                              builder: (_) => DonationMap(item: item),
                            ),
                            icon: Icon(
                              Icons.location_on_outlined,
                              color: _appPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.isOwner &&
                      (item['pickupAddress']?.toString().isNotEmpty ??
                          false)) ...[
                    const SizedBox(height: 8),
                    _detailPill(
                      Icons.place_outlined,
                      item['pickupAddress'].toString(),
                    ),
                  ],
                  if (!widget.isOwner && status == 'RESERVED')
                    Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Pickup is being arranged',
                        style: TextStyle(
                          color: _appWarning,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (!widget.isOwner &&
                      Api.instance.role == 'RECIPIENT' &&
                      (status == 'AVAILABLE' ||
                          item['_requestedByCurrentUser'] == true)) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => contactDonor(context),
                            icon: const Icon(Icons.chat_bubble_outline_rounded),
                            label: const Text(
                              'Message',
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: item['_requestedByCurrentUser'] == true
                                ? null
                                : () => request(context),
                            icon: Icon(
                              item['_requestedByCurrentUser'] == true
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.volunteer_activism_rounded,
                            ),
                            label: Text(
                              item['_requestedByCurrentUser'] == true
                                  ? 'Requested'
                                  : 'Request item',
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoArrow({
    required IconData icon,
    required VoidCallback onPressed,
  }) => Material(
    color: const Color(0xaa101719),
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: icon == Icons.chevron_left_rounded
          ? 'Previous photo'
          : 'Next photo',
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: Colors.white, size: 25),
    ),
  );

  Widget _photoPlaceholder() => Container(
    color: _appSurface,
    alignment: Alignment.center,
    child: Icon(Icons.volunteer_activism_rounded, size: 42, color: _appPrimary),
  );

  Widget _detailPill(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: _appSurface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _appPrimary),
        const SizedBox(width: 5),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _appText,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _imageCountPill(int current, int count) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xcc101719),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '$current/$count',
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
  );

  Future<void> edit(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => DonationForm(donation: item, onSaved: widget.onChanged),
    );
  }

  Future<void> viewDonor(BuildContext context) async {
    final donorId = item['donorId'];
    if (donorId is! int) {
      snack(context, 'Donor profile is unavailable.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DonorProfilePage(donorId: donorId)),
    );
  }

  Future<void> contactDonor(BuildContext context) async {
    try {
      final response = await Api.instance.dio.post(
        '/donations/${item['id']}/conversation',
      );
      if (context.mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatPage(
              conversation: Map<String, dynamic>.from(response.data),
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (context.mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not start a conversation with the donor.',
        );
      }
    }
  }

  Future<void> delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this listing?'),
        content: const Text(
          'The listing will be removed from available resources. Any pending requests will be declined.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep listing'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete listing'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Api.instance.dio.delete('/donations/${item['id']}');
      widget.onChanged?.call();
      if (context.mounted) snack(context, 'Listing deleted.');
    } on DioException catch (e) {
      if (context.mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'This listing could not be deleted.',
        );
      }
    }
  }

  Future<void> request(BuildContext context) async {
    final qty = TextEditingController(text: '1'), msg = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Request item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            TextField(
              controller: msg,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.dio.post(
        '/donations/${item['id']}/requests',
        data: {'quantity': int.tryParse(qty.text) ?? 1, 'message': msg.text},
      );
      if (mounted) {
        setState(() => item['_requestedByCurrentUser'] = true);
      }
      if (context.mounted) snack(context, 'Request sent.');
    } on DioException catch (e) {
      if (context.mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Request could not be sent.',
        );
      }
    }
  }
}

class DonationDetailsPage extends StatelessWidget {
  const DonationDetailsPage({
    super.key,
    required this.item,
    required this.isOwner,
    this.onChanged,
  });

  final Map<String, dynamic> item;
  final bool isOwner;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Listing details')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      children: [
        DonationCard(
          item: item,
          isOwner: isOwner,
          onChanged: onChanged,
          showDetails: true,
        ),
      ],
    ),
  );
}

class ListingPhotoViewer extends StatefulWidget {
  const ListingPhotoViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  final List<String> photos;
  final int initialIndex;

  @override
  State<ListingPhotoViewer> createState() => _ListingPhotoViewerState();
}

class _ListingPhotoViewerState extends State<ListingPhotoViewer> {
  late final PageController controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int currentIndex = widget.initialIndex;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseUri = Uri.parse(Api.instance.dio.options.baseUrl);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${currentIndex + 1} / ${widget.photos.length}'),
      ),
      body: PageView.builder(
        controller: controller,
        itemCount: widget.photos.length,
        onPageChanged: (index) => setState(() => currentIndex = index),
        itemBuilder: (_, index) => Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Image.network(
              baseUri.resolve(widget.photos[index]).toString(),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
                size: 56,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<Widget> _donationPhotoStrip(Map<String, dynamic> item) {
  final paths = (item['imageUrls'] as List? ?? []).whereType<String>().toList();
  if (paths.isEmpty) return const [];
  final baseUri = Uri.parse(Api.instance.dio.options.baseUrl);
  return [
    const SizedBox(height: 12),
    SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: paths.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            baseUri.resolve(paths[index]).toString(),
            width: 200,
            height: 150,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 200,
              height: 150,
              color: Colors.black12,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
      ),
    ),
  ];
}

class DonationForm extends StatefulWidget {
  const DonationForm({super.key, this.onSaved, this.donation});
  final VoidCallback? onSaved;
  final Map<String, dynamic>? donation;
  @override
  State<DonationForm> createState() => _DonationFormState();
}

class _DonationFormState extends State<DonationForm> {
  final title = TextEditingController(),
      description = TextEditingController(),
      qty = TextEditingController(text: '1'),
      aiPrompt = TextEditingController(),
      address = TextEditingController(),
      city = TextEditingController();
  final ImagePicker imagePicker = ImagePicker();
  final Set<String> uploadedPhotoPaths = {};
  final List<XFile> photos = [];
  ll.LatLng? pickupLocation;
  String cat = 'FOOD', condition = 'GOOD';
  bool busy = false;
  bool generating = false;
  int? createdDonationId;
  bool get isEditing => widget.donation != null;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    qty.dispose();
    aiPrompt.dispose();
    address.dispose();
    city.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final donation = widget.donation;
    if (donation == null) return;
    title.text = donation['title']?.toString() ?? '';
    description.text = donation['description']?.toString() ?? '';
    qty.text = (donation['quantity'] ?? 1).toString();
    address.text = donation['pickupAddress']?.toString() ?? '';
    city.text = donation['city']?.toString() ?? '';
    cat = donation['category']?.toString() ?? cat;
    condition = donation['condition']?.toString() ?? condition;
    final lat = donation['latitude'];
    final lon = donation['longitude'];
    if (lat is num && lon is num) {
      pickupLocation = ll.LatLng(lat.toDouble(), lon.toDouble());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          createdDonationId != null
              ? 'Finish photo upload'
              : isEditing
              ? 'Edit listing'
              : 'Share a resource',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (!isEditing && createdDonationId == null) ...[
          const SizedBox(height: 4),
          Text(
            'Help someone nearby by sharing something useful.',
            style: TextStyle(
              color: _appMuted,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    ),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isEditing) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _appPrimary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _appPrimary.withValues(alpha: .28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: _appPrimary,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Generate with AI',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: busy || generating
                              ? null
                              : generateListingDraft,
                          child: Text(generating ? 'Thinking…' : 'Suggest'),
                        ),
                      ],
                    ),
                    TextField(
                      controller: aiPrompt,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Briefly describe what you are donating',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Suggestions fill the form; review or edit them before posting.',
                      style: TextStyle(fontSize: 11, color: _appMuted),
                    ),
                  ],
                ),
              ),
            ],
            _sectionCard(
              'Item details',
              'Give your donation a clear title and useful details.',
              [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(
                    labelText: 'Listing title',
                    hintText: 'e.g. Children’s winter jackets',
                  ),
                ),
                DropdownButtonFormField(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: donationCategories
                      .map(
                        (x) =>
                            DropdownMenuItem(value: x, child: Text(pretty(x))),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => cat = v!),
                ),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText:
                        'Describe the item and how it could help someone.',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
            _sectionCard(
              'Photos',
              'Add up to five clear photos so people know what to expect.',
              [_photoUploadArea()],
            ),
            if (photos.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(photos.length, (index) {
                  final photo = photos[index];
                  return InputChip(
                    avatar: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.file(
                        File(photo.path),
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                      ),
                    ),
                    label: Text('Photo ${index + 1}'),
                    onDeleted: busy || createdDonationId != null
                        ? null
                        : () => setState(() => photos.removeAt(index)),
                  );
                }),
              ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'PNG or JPEG, up to 8 MB each. Maximum 5 photos.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            _sectionCard('Quantity and condition', null, [
              TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quantity available',
                ),
              ),
              DropdownButtonFormField(
                initialValue: condition,
                decoration: const InputDecoration(labelText: 'Item condition'),
                items: const ['NEW', 'LIKE_NEW', 'GOOD', 'FAIR', 'NEEDS_REPAIR']
                    .map(
                      (x) => DropdownMenuItem(value: x, child: Text(pretty(x))),
                    )
                    .toList(),
                onChanged: (v) => setState(() => condition = v!),
              ),
            ]),
            _sectionCard(
              'Pickup details',
              'Choose where the recipient can collect it.',
              [
                TextField(
                  controller: address,
                  decoration: const InputDecoration(
                    labelText: 'Pickup address',
                    hintText: 'Street, area, or nearby landmark',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: busy || createdDonationId != null
                      ? null
                      : choosePickupLocation,
                  icon: const Icon(Icons.place_outlined),
                  label: Text(
                    pickupLocation == null
                        ? 'Choose on map'
                        : 'Pickup point selected',
                  ),
                ),
                if (!MapTilerMap.enabled)
                  Text(
                    'Configure MAPTILER_API_KEY in mobile/maptiler.env.json to select a map pin.',
                    style: TextStyle(fontSize: 12, color: _appMuted),
                  ),
                TextField(
                  controller: city,
                  decoration: const InputDecoration(labelText: 'City'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(
          busy
              ? (createdDonationId == null
                    ? (isEditing ? 'Saving…' : 'Publishing…')
                    : 'Uploading…')
              : (createdDonationId == null
                    ? (isEditing ? 'Save changes' : 'Publish')
                    : 'Retry photo upload'),
        ),
      ),
    ],
  );

  Widget _sectionCard(String title, String? subtitle, List<Widget> children) =>
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _appSurface.withValues(alpha: .52),
          border: Border.all(color: _appOutline.withValues(alpha: .65)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(subtitle, style: TextStyle(color: _appMuted, fontSize: 11)),
            ],
            const SizedBox(height: 10),
            ...children.map(
              (child) =>
                  Padding(padding: const EdgeInsets.only(top: 8), child: child),
            ),
          ],
        ),
      );

  Widget _photoUploadArea() {
    final count =
        (widget.donation?['imageUrls'] as List? ?? []).length + photos.length;
    final canAdd = !busy && createdDonationId == null && count < 5;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      decoration: BoxDecoration(
        color: _appSurface.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _appOutline.withValues(alpha: .8)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            color: _appPrimary,
            size: 28,
          ),
          const SizedBox(height: 5),
          Text(
            '$count of 5 photos added',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'PNG or JPEG · up to 8 MB each',
            style: TextStyle(color: _appMuted, fontSize: 11),
          ),
          const SizedBox(height: 7),
          OutlinedButton(
            onPressed: canAdd ? pickPhotos : null,
            child: const Text('Choose photos'),
          ),
        ],
      ),
    );
  }

  Future<void> generateListingDraft() async {
    final prompt = aiPrompt.text.trim();
    if (prompt.isEmpty) {
      snack(context, 'Describe the item first.');
      return;
    }
    setState(() => generating = true);
    try {
      final response = await Api.instance.dio.post(
        '/donations/draft',
        data: {'description': prompt},
      );
      if (!mounted) return;
      final draft = Map<String, dynamic>.from(response.data as Map);
      title.text = draft['title']?.toString() ?? '';
      cat = donationCategories.contains(draft['category'])
          ? draft['category'] as String
          : 'OTHER';
      description.text = draft['description']?.toString() ?? prompt;
      qty.text = (draft['quantity'] ?? 1).toString();
      snack(context, 'AI suggestions added. Review them before posting.');
    } on DioException catch (e) {
      if (mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ?? 'Could not generate suggestions. You can still fill in the form manually.',
        );
      }
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  Future<void> choosePickupLocation() async {
    if (!MapTilerMap.enabled) {
      snack(
        context,
        'Configure MAPTILER_API_KEY in mobile/maptiler.env.json to choose a pickup point.',
      );
      return;
    }
    final selected = await showDialog<PickedLocation>(
      context: context,
      builder: (_) => MapLocationPicker(
        initialLocation: pickupLocation,
        requireAddress: true,
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        pickupLocation = selected.point;
        if (selected.address?.isNotEmpty == true) {
          address.text = selected.address!;
        }
        if (selected.city?.isNotEmpty == true) {
          city.text = selected.city!;
        }
      });
    }
  }

  Future<void> pickPhotos() async {
    final remaining =
        5 -
        photos.length -
        (widget.donation?['imageUrls'] as List? ?? []).length;
    if (remaining <= 0) {
      snack(context, 'A donation can have up to 5 photos.');
      return;
    }
    try {
      final picked = await imagePicker.pickMultiImage(
        limit: remaining,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (!mounted || picked.isEmpty) return;
      final accepted = picked.take(remaining).toList();
      final supported = accepted.where((photo) {
        final extension = photo.name.toLowerCase().split('.').last;
        return extension == 'png' || extension == 'jpg' || extension == 'jpeg';
      }).toList();
      setState(() => photos.addAll(supported));
      if (supported.length != accepted.length) {
        snack(context, 'Only PNG and JPEG photos are supported.');
      }
      if (picked.length > remaining) {
        snack(context, 'Only five photos can be added to one donation.');
      }
    } catch (_) {
      if (mounted) snack(context, 'Could not open the photo picker.');
    }
  }

  Future<void> save() async {
    if (busy) return;
    if (createdDonationId == null &&
        MapTilerMap.enabled &&
        pickupLocation == null) {
      snack(context, 'Choose the pickup point on the map before publishing.');
      return;
    }
    if (createdDonationId == null && address.text.trim().isEmpty) {
      snack(context, 'Choose a map location or enter the pickup address.');
      return;
    }
    setState(() => busy = true);
    try {
      if (createdDonationId == null) {
        final payload = {
          'title': title.text.trim(),
          'category': cat,
          'description': description.text.trim(),
          'condition': condition,
          'quantity': int.tryParse(qty.text) ?? 1,
          'pickupAddress': address.text.trim(),
          'city': city.text.trim(),
          if (pickupLocation != null) 'latitude': pickupLocation!.latitude,
          if (pickupLocation != null) 'longitude': pickupLocation!.longitude,
        };
        final response = await Api.instance.dio.request(
          isEditing ? '/donations/${widget.donation!['id']}' : '/donations',
          options: Options(method: isEditing ? 'PUT' : 'POST'),
          data: payload,
        );
        final id = isEditing
            ? widget.donation!['id']
            : (response.data as Map<String, dynamic>)['id'];
        if (id is! int) throw StateError('The donation was not returned.');
        if (mounted) setState(() => createdDonationId = id);
      }
      await uploadPhotos();
      if (mounted) {
        widget.onSaved?.call();
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              (createdDonationId == null
                  ? (isEditing
                        ? 'Could not update this listing. Check required fields.'
                        : 'Check required fields.')
                  : 'Listing saved, but a photo could not be uploaded. Tap Retry photo upload.'),
        );
      }
    } on StateError catch (e) {
      if (mounted) snack(context, e.message.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> uploadPhotos() async {
    final donationId = createdDonationId;
    if (donationId == null) return;
    for (final photo in photos) {
      if (uploadedPhotoPaths.contains(photo.path)) continue;
      final extension = photo.name.toLowerCase().split('.').last;
      final subtype = switch (extension) {
        'png' => 'png',
        'jpg' || 'jpeg' => 'jpeg',
        _ => null,
      };
      if (subtype == null) {
        throw StateError('Please choose PNG or JPEG photos.');
      }
      await Api.instance.dio.post(
        '/donations/$donationId/images',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(
            photo.path,
            filename: photo.name,
            contentType: DioMediaType('image', subtype),
          ),
        }),
      );
      uploadedPhotoPaths.add(photo.path);
    }
  }
}

const donationCategories = [
  'FOOD',
  'CLOTHING',
  'ELECTRONICS',
  'BOOKS',
  'FURNITURE',
  'TOYS',
  'HOUSEHOLD',
  'OTHER',
];

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.conversation});
  final Map<String, dynamic> conversation;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final List<Map<String, dynamic>> messages = [];
  WebSocketChannel? channel;
  StreamSubscription<AppCallSignal>? appCallSubscription;
  Timer? messageRefreshTimer;
  bool connected = false;
  String? error;
  bool blockedByMe = false;
  bool blockedYou = false;
  final recorder = AudioRecorder();
  bool recordingVoice = false;
  bool sendingVoice = false;
  bool sendingImage = false;
  String? voiceRecordingPath;
  Duration voiceRecordingDuration = Duration.zero;
  Timer? voiceRecordingTimer;
  RTCPeerConnection? peerConnection;
  MediaStream? localAudio;
  bool callActive = false;
  bool callBusy = false;
  String? callLabel;
  bool incomingCall = false;
  bool micMuted = false;
  bool speakerOn = false;
  String? remoteCallName;
  Map<String, dynamic>? pendingCallOffer;
  Duration callDuration = Duration.zero;
  Timer? callDurationTimer;
  bool remoteCallDescriptionSet = false;
  final List<RTCIceCandidate> pendingIceCandidates = [];
  int get conversationId => widget.conversation['id'] as int;
  @override
  void initState() {
    super.initState();
    AppCallSignaling.instance.watchConversation(widget.conversation);
    AppCallSignaling.instance.setChatOpen(conversationId);
    appCallSubscription = AppCallSignaling.instance.signals.stream.listen((
      event,
    ) {
      if (event.conversationId == conversationId) {
        unawaited(handleCallSignal(event.data));
      }
    });
    final pendingSignals = AppCallSignaling.instance.takePendingSignals(
      conversationId,
    );
    if (pendingSignals.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final signal in pendingSignals) {
          if (!mounted) break;
          unawaited(handleCallSignal(signal));
        }
      });
    }
    load();
    connect();
    loadBlockStatus();
    messageRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) load(silent: true);
    });
  }

  Future<void> loadBlockStatus() async {
    final otherId = (widget.conversation['otherUserId'] as num?)?.toInt();
    if (otherId == null) return;
    try {
      final response = await Api.instance.dio.get('/users/$otherId/block');
      if (mounted)
        setState(() {
          blockedByMe = response.data['blockedByMe'] == true;
          blockedYou = response.data['blockedYou'] == true;
        });
    } on DioException {}
  }

  Future<void> toggleBlock() async {
    final otherId = (widget.conversation['otherUserId'] as num?)?.toInt();
    if (otherId == null) return;
    final willBlock = !blockedByMe;
    if (willBlock) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Block this person?'),
          content: const Text(
            'They will not be able to send you messages, and you will not be able to message them. You can unblock them later from this chat.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Block'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }
    try {
      final response = willBlock
          ? await Api.instance.dio.put('/users/$otherId/block')
          : await Api.instance.dio.delete('/users/$otherId/block');
      if (mounted)
        setState(() {
          blockedByMe = response.data['blockedByMe'] == true;
          blockedYou = response.data['blockedYou'] == true;
        });
      if (mounted)
        snack(context, willBlock ? 'Person blocked.' : 'Person unblocked.');
    } on DioException catch (e) {
      if (mounted)
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not update block settings.',
        );
    }
  }

  Future<void> load({bool silent = false}) async {
    try {
      final response = await Api.instance.dio.get(
        '/conversations/$conversationId/messages',
      );
      if (!mounted) return;
      final fetched = (response.data as List)
          .map((x) => Map<String, dynamic>.from(x))
          .toList();
      final knownIds = messages.map((message) => message['id']).toSet();
      final added = fetched.any((message) => !knownIds.contains(message['id']));
      fetched.sort((a, b) {
        final aTime =
            DateTime.tryParse(a['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            DateTime.tryParse(b['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return aTime.compareTo(bTime);
      });
      setState(() {
        messages
          ..clear()
          ..addAll(fetched);
        error = null;
      });
      if (added) _scrollToLatest();
    } on DioException catch (e) {
      if (!silent && mounted) {
        setState(
          () => error =
              e.response?.data?['message']?.toString() ??
              'Could not load chat history.',
        );
      }
    }
  }

  void _upsertMessage(Map<String, dynamic> message) {
    if (!mounted) return;
    final wasNew = !messages.any((m) => m['id'] == message['id']);
    setState(() {
      final index = messages.indexWhere((m) => m['id'] == message['id']);
      if (index < 0) {
        messages.add(message);
      } else {
        messages[index] = message;
      }
      messages.sort((a, b) {
        final aTime =
            DateTime.tryParse(a['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            DateTime.tryParse(b['createdAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return aTime.compareTo(bTime);
      });
    });
    if (wasNew) _scrollToLatest();
  }

  Future<void> _showMessageActions(Map<String, dynamic> message) async {
    if (message['deleted'] == true) return;
    final mine = (message['senderId'] as num?)?.toInt() == Api.instance.userId;
    final isText = message['kind']?.toString() == 'TEXT';
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isText)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy message'),
                onTap: () => Navigator.pop(sheetContext, 'copy'),
              ),
            if (mine && isText)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit message'),
                onTap: () => Navigator.pop(sheetContext, 'edit'),
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete message'),
                textColor: Theme.of(sheetContext).colorScheme.error,
                iconColor: Theme.of(sheetContext).colorScheme.error,
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'copy') {
      await Clipboard.setData(
        ClipboardData(text: message['body']?.toString() ?? ''),
      );
      if (mounted) snack(context, 'Message copied.');
      return;
    }

    if (action == 'edit') {
      final controller = TextEditingController(
        text: message['body']?.toString() ?? '',
      );
      final editedText = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit message'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 1,
            maxLines: 5,
            maxLength: 4000,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      final updatedText = editedText?.trim();
      controller.dispose();
      if (!mounted || updatedText == null || updatedText.isEmpty) return;
      if (updatedText == message['body']?.toString()) return;
      try {
        final response = await Api.instance.dio.put(
          '/conversations/$conversationId/messages/${message['id']}',
          data: {'body': updatedText},
        );
        _upsertMessage(Map<String, dynamic>.from(response.data));
      } on DioException catch (e) {
        if (!mounted) return;
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not edit this message.',
        );
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('This message will be removed for both people.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      final response = await Api.instance.dio.delete(
        '/conversations/$conversationId/messages/${message['id']}',
      );
      if (!mounted) return;
      _upsertMessage(Map<String, dynamic>.from(response.data as Map));
      snack(context, 'Message deleted.');
    } on DioException catch (e) {
      if (!mounted) return;
      snack(
        context,
        e.response?.data?['message']?.toString() ??
            'Could not delete this message.',
      );
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> connect() async {
    try {
      final base = Uri.parse(Api.instance.dio.options.baseUrl);
      final uri = base.replace(
        scheme: base.scheme == 'https' ? 'wss' : 'ws',
        path: '/ws',
        query: null,
      );
      final socket = WebSocketChannel.connect(uri);
      channel = socket;
      await socket.ready;
      final auth =
          Api.instance.dio.options.headers['Authorization']?.toString() ?? '';
      socket.sink.add(
        'CONNECT\naccept-version:1.2\nhost:${uri.host}\nAuthorization:$auth\n\n\u0000',
      );
      socket.stream.listen(
        (frame) {
          final text = frame.toString();
          if (text.startsWith('CONNECTED')) {
            socket.sink.add(
              'SUBSCRIBE\nid:rdp-$conversationId\ndestination:/topic/conversations/$conversationId\nack:auto\n\n\u0000',
            );
            if (mounted) setState(() => connected = true);
          } else if (text.startsWith('MESSAGE')) {
            final split = text.indexOf('\n\n');
            if (split < 0) return;
            final body = text
                .substring(split + 2)
                .replaceAll('\u0000', '')
                .trim();
            try {
              final item = Map<String, dynamic>.from(jsonDecode(body));
              if (item['event'] != 'call' && mounted) {
                _upsertMessage(item);
              }
            } catch (_) {}
          } else if (text.startsWith('ERROR') && mounted) {
            setState(() => error = 'Chat connection rejected. Sign in again.');
          }
        },
        onError: (_) {
          if (mounted) setState(() => connected = false);
        },
        onDone: () {
          if (mounted) setState(() => connected = false);
        },
      );
    } catch (_) {
      if (mounted) setState(() => connected = false);
    }
  }

  void send() {
    final body = input.text.trim();
    if (body.isEmpty || !connected || blockedByMe || blockedYou) return;
    channel?.sink.add(
      'SEND\ndestination:/app/chat/$conversationId\ncontent-type:application/json\n\n${jsonEncode({'body': body})}\u0000',
    );
    input.clear();
  }

  void sendCallSignal(String type, [Map<String, dynamic> data = const {}]) {
    if (!connected) return;
    channel?.sink.add(
      'SEND\ndestination:/app/calls/$conversationId\ncontent-type:application/json\n\n${jsonEncode({'signalType': type, 'signal': data})}\u0000',
    );
  }

  Future<RTCPeerConnection> _createCallPeer() async {
    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });
    peerConnection = pc;
    localAudio = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
    for (final track in localAudio!.getAudioTracks()) {
      track.enabled = !micMuted;
      await pc.addTrack(track, localAudio!);
    }
    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) sendCallSignal('ice', candidate.toMap());
    };
    pc.onConnectionState = (state) {
      if (mounted) {
        setState(() {
          callActive =
              state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
          callLabel = callActive ? 'Voice call connected' : state.name;
          if (callActive && callDurationTimer == null) {
            callDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
              if (mounted) {
                setState(() => callDuration += const Duration(seconds: 1));
              }
            });
          }
        });
      }
    };
    return pc;
  }

  Future<void> startCall() async {
    if (blockedByMe || blockedYou || callBusy) return;
    if (!connected) {
      snack(context, 'Connect to chat before calling.');
      return;
    }
    setState(() {
      callBusy = true;
      callLabel = 'Calling…';
      incomingCall = false;
      remoteCallName = widget.conversation['otherUserName']?.toString();
      callDuration = Duration.zero;
    });
    try {
      final pc = await _createCallPeer();
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      sendCallSignal('offer', {'sdp': offer.sdp, 'type': offer.type});
    } catch (e) {
      await _closeCall();
      if (mounted) snack(context, 'Could not start voice call: $e');
    } finally {
      if (mounted) setState(() => callBusy = false);
    }
  }

  Future<void> handleCallSignal(Map<String, dynamic> event) async {
    final peerId = (widget.conversation['otherUserId'] as num?)?.toInt();
    if (peerId == null || (event['senderId'] as num?)?.toInt() != peerId)
      return;
    final type = event['signalType']?.toString();
    final signal = Map<String, dynamic>.from(
      event['signal'] as Map? ?? const {},
    );
    if (type == 'offer') {
      if (callBusy || peerConnection != null) return;
      HapticFeedback.vibrate();
      _startIncomingRingtone();
      pendingCallOffer = signal;
      if (mounted) {
        setState(() {
          callBusy = true;
          incomingCall = true;
          callLabel = 'Incoming call';
          remoteCallName = event['senderName']?.toString() ?? 'ShareKind user';
        });
      }
    } else if (type == 'answer' && peerConnection != null) {
      await peerConnection!.setRemoteDescription(
        RTCSessionDescription(
          signal['sdp']?.toString(),
          signal['type']?.toString(),
        ),
      );
      remoteCallDescriptionSet = true;
      for (final candidate in pendingIceCandidates) {
        await peerConnection!.addCandidate(candidate);
      }
      pendingIceCandidates.clear();
      if (mounted) setState(() => callLabel = 'Connecting voice call…');
    } else if (type == 'ice' && peerConnection != null) {
      final candidate = RTCIceCandidate(
        signal['candidate']?.toString(),
        signal['sdpMid']?.toString(),
        (signal['sdpMLineIndex'] as num?)?.toInt(),
      );
      if (remoteCallDescriptionSet) {
        await peerConnection!.addCandidate(candidate);
      } else {
        pendingIceCandidates.add(candidate);
      }
    } else if (type == 'ice') {
      pendingIceCandidates.add(
        RTCIceCandidate(
          signal['candidate']?.toString(),
          signal['sdpMid']?.toString(),
          (signal['sdpMLineIndex'] as num?)?.toInt(),
        ),
      );
    } else if (type == 'reject') {
      await _closeCall();
      if (mounted) snack(context, 'Call declined.');
    } else if (type == 'end') {
      await _closeCall();
      if (mounted) snack(context, 'Call ended.');
    }
  }

  Future<void> acceptIncomingCall() async {
    await _stopIncomingRingtone();
    final signal = pendingCallOffer;
    if (signal == null) return;
    pendingCallOffer = null;
    setState(() {
      incomingCall = false;
      callLabel = 'Connecting…';
      callDuration = Duration.zero;
    });
    try {
      final pc = await _createCallPeer();
      await pc.setRemoteDescription(
        RTCSessionDescription(
          signal['sdp']?.toString(),
          signal['type']?.toString(),
        ),
      );
      remoteCallDescriptionSet = true;
      for (final candidate in pendingIceCandidates) {
        await pc.addCandidate(candidate);
      }
      pendingIceCandidates.clear();
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      sendCallSignal('answer', {'sdp': answer.sdp, 'type': answer.type});
    } catch (e) {
      await _closeCall();
      if (mounted) snack(context, 'Could not answer call: $e');
    }
  }

  Future<void> declineIncomingCall() async {
    await _stopIncomingRingtone();
    pendingCallOffer = null;
    sendCallSignal('reject');
    await _closeCall();
  }

  Future<void> toggleCallMic() async {
    micMuted = !micMuted;
    for (final track in localAudio?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !micMuted;
    }
    if (mounted) setState(() {});
  }

  Future<void> toggleCallSpeaker() async {
    final next = !speakerOn;
    try {
      await Helper.setSpeakerphoneOn(next);
      if (mounted) setState(() => speakerOn = next);
    } catch (e) {
      if (mounted) snack(context, 'Could not change audio output: $e');
    }
  }

  Future<void> endCall() async {
    sendCallSignal('end');
    await _closeCall();
  }

  Future<void> _closeCall() async {
    await _stopIncomingRingtone();
    final pc = peerConnection;
    peerConnection = null;
    await pc?.close();
    final stream = localAudio;
    localAudio = null;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
    remoteCallDescriptionSet = false;
    pendingIceCandidates.clear();
    callDurationTimer?.cancel();
    callDurationTimer = null;
    pendingCallOffer = null;
    try {
      await Helper.setSpeakerphoneOn(false);
    } catch (_) {}
    if (mounted)
      setState(() {
        callActive = false;
        callBusy = false;
        callLabel = null;
        incomingCall = false;
        micMuted = false;
        speakerOn = false;
        callDuration = Duration.zero;
      });
  }

  final AudioPlayer ringtonePlayer = AudioPlayer();

  Future<void> _startIncomingRingtone() async {
    try {
      await ringtonePlayer.setAsset('assets/audio/sharekind_ringtone.wav');
      await ringtonePlayer.setLoopMode(LoopMode.one);
      unawaited(ringtonePlayer.play());
    } catch (error) {
      debugPrint('Could not play the incoming call ringtone: $error');
    }
  }

  Future<void> _stopIncomingRingtone() async {
    try {
      if (ringtonePlayer.playing) await ringtonePlayer.stop();
    } catch (_) {}
  }

  Future<void> toggleVoiceRecording() async {
    if (blockedByMe || blockedYou) return;
    if (recordingVoice) {
      await sendVoiceRecording();
      return;
    }
    if (sendingVoice) return;
    try {
      if (!await recorder.hasPermission()) {
        snack(
          context,
          'Microphone permission is required to record a voice message.',
        );
        return;
      }
      voiceRecordingPath =
          '${Directory.systemTemp.path}/sharekind-${DateTime.now().microsecondsSinceEpoch}.m4a';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 24000,
        ),
        path: voiceRecordingPath!,
      );
      voiceRecordingDuration = Duration.zero;
      voiceRecordingTimer?.cancel();
      voiceRecordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted)
          setState(() => voiceRecordingDuration += const Duration(seconds: 1));
      });
      if (mounted) setState(() => recordingVoice = true);
    } catch (e) {
      voiceRecordingPath = null;
      if (mounted) snack(context, 'Could not start recording: $e');
    }
  }

  Future<void> cancelVoiceRecording() async {
    voiceRecordingTimer?.cancel();
    voiceRecordingTimer = null;
    try {
      await recorder.cancel();
    } catch (_) {}
    final path = voiceRecordingPath;
    voiceRecordingPath = null;
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    if (mounted)
      setState(() {
        recordingVoice = false;
        voiceRecordingDuration = Duration.zero;
      });
  }

  Future<void> sendVoiceRecording() async {
    voiceRecordingTimer?.cancel();
    voiceRecordingTimer = null;
    if (mounted) setState(() => sendingVoice = true);
    String? path;
    try {
      path = await recorder.stop();
      voiceRecordingPath = null;
      if (mounted) setState(() => recordingVoice = false);
      final filePath = path;
      if (filePath == null) throw StateError('The recording is empty.');
      final response = await Api.instance.dio.post(
        '/conversations/$conversationId/voice',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: 'voice.m4a'),
        }),
      );
      final message = Map<String, dynamic>.from(response.data);
      _upsertMessage(message);
    } catch (e) {
      final data = e is DioException ? e.response?.data : null;
      final serverMessage = data is Map ? data['message']?.toString() : null;
      if (mounted)
        snack(
          context,
          serverMessage ?? 'Could not record or send voice message: $e',
        );
    } finally {
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (mounted)
        setState(() {
          sendingVoice = false;
          recordingVoice = false;
          voiceRecordingDuration = Duration.zero;
        });
    }
  }

  Future<void> sendGalleryImage() async {
    if (blockedByMe || blockedYou || sendingImage || recordingVoice) return;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (image == null || !mounted) return;
      setState(() => sendingImage = true);
      final response = await Api.instance.dio.post(
        '/conversations/$conversationId/images',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(
            image.path,
            filename: image.name,
          ),
        }),
      );
      _upsertMessage(Map<String, dynamic>.from(response.data));
    } on DioException catch (e) {
      if (mounted) {
        snack(
          context,
          e.response?.data is Map
              ? e.response?.data['message']?.toString() ??
                    'Could not send this image.'
              : 'Could not send this image. Check your connection.',
        );
      }
    } catch (e) {
      if (mounted) snack(context, 'Could not select or send this image: $e');
    } finally {
      if (mounted) setState(() => sendingImage = false);
    }
  }

  void viewLocation(double latitude, double longitude, String title) {
    showDialog<void>(
      context: context,
      builder: (c) => DonationMap(
        item: {'latitude': latitude, 'longitude': longitude, 'title': title},
      ),
    );
  }

  Future<void> _openOtherProfile() async {
    final userId = (widget.conversation['otherUserId'] as num?)?.toInt();
    if (userId == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PublicProfilePage(userId: userId),
      ),
    );
  }

  String _messageTime(Map<String, dynamic> message) {
    final sentAt = DateTime.tryParse(message['createdAt']?.toString() ?? '')
        ?.toLocal();
    if (sentAt == null) return '';
    return '${sentAt.hour.toString().padLeft(2, '0')}:${sentAt.minute.toString().padLeft(2, '0')}';
  }

  bool _startsChatDay(int index) {
    if (index <= 0) return true;
    DateTime? at(int i) =>
        DateTime.tryParse(messages[i]['createdAt']?.toString() ?? '')
            ?.toLocal();
    final current = at(index);
    final previous = at(index - 1);
    if (current == null || previous == null) return false;
    return current.year != previous.year ||
        current.month != previous.month ||
        current.day != previous.day;
  }

  String _chatDayLabel(Map<String, dynamic> message) {
    final date = DateTime.tryParse(message['createdAt']?.toString() ?? '')
        ?.toLocal();
    if (date == null) return 'Messages';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  String get _callTime =>
      '${callDuration.inMinutes.remainder(60).toString().padLeft(2, '0')}:${callDuration.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  Widget _callScreen() {
    final name = remoteCallName ?? 'ShareKind user';
    final status = incomingCall
        ? 'Incoming voice call'
        : callActive
        ? _callTime
        : callLabel ?? 'Connecting…';
    Widget roundControl({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      bool selected = false,
    }) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          onPressed: onTap,
          iconSize: 28,
          style: IconButton.styleFrom(
            fixedSize: const Size(64, 64),
            backgroundColor: selected
                ? _appPrimary
                : _appPrimary.withValues(alpha: .2),
            foregroundColor: selected ? _appOnPrimary : _appText,
          ),
          icon: Icon(icon),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: _appMuted, fontSize: 12)),
      ],
    );

    return Material(
      color: _appSurface,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_appPrimaryContainer, _appSurface, _appBackground],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 30),
            child: Column(
              children: [
                const Text(
                  'SHAREKIND  ·  AUDIO CALL',
                  style: TextStyle(
                    color: Colors.white54,
                    letterSpacing: 1.4,
                    fontSize: 12,
                  ),
                ),
                const Spacer(flex: 2),
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _appPrimary.withValues(alpha: .16),
                    border: Border.all(color: Colors.white24, width: 2),
                  ),
                  child: Center(
                    child: Text(
                      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                      style: TextStyle(
                        fontSize: 56,
                        fontWeight: FontWeight.w600,
                        color: _appPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  status,
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const Spacer(flex: 3),
                if (!incomingCall) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      roundControl(
                        icon: micMuted ? Icons.mic_off : Icons.mic,
                        label: micMuted ? 'Unmute' : 'Mute',
                        selected: micMuted,
                        onTap: toggleCallMic,
                      ),
                      roundControl(
                        icon: speakerOn ? Icons.volume_up : Icons.hearing,
                        label: speakerOn ? 'Speaker' : 'Earpiece',
                        selected: speakerOn,
                        onTap: toggleCallSpeaker,
                      ),
                    ],
                  ),
                  const SizedBox(height: 38),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (incomingCall) ...[
                      _callActionButton(
                        icon: Icons.call_end,
                        label: 'Decline',
                        color: _appError,
                        onTap: declineIncomingCall,
                      ),
                      const SizedBox(width: 52),
                      _callActionButton(
                        icon: Icons.call,
                        label: 'Accept',
                        color: _appSuccess,
                        onTap: acceptIncomingCall,
                      ),
                    ] else
                      _callActionButton(
                        icon: Icons.call_end,
                        label: callActive ? 'End call' : 'Cancel',
                        color: _appError,
                        onTap: endCall,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _callActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.filled(
        onPressed: onTap,
        iconSize: 32,
        style: IconButton.styleFrom(
          fixedSize: const Size(72, 72),
          backgroundColor: color,
          foregroundColor: Colors.white,
        ),
        icon: Icon(icon),
      ),
      const SizedBox(height: 8),
      Text(label, style: const TextStyle(color: Colors.white70)),
    ],
  );

  Widget messageContent(Map<String, dynamic> message) {
    final kind = message['kind']?.toString() ?? 'TEXT';
    if (message['deleted'] == true) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline_rounded, size: 17, color: _appMuted),
          const SizedBox(width: 7),
          Text(
            'This message was deleted',
            style: TextStyle(
              color: _appMuted,
              fontStyle: FontStyle.italic,
              fontSize: 13,
            ),
          ),
        ],
      );
    }
    if (kind == 'IMAGE') {
      final path = message['attachmentUrl']?.toString() ?? '';
      return ChatImageTile(
        url: Uri.parse(Api.instance.dio.options.baseUrl)
            .resolve(path)
            .toString(),
      );
    }
    if (kind == 'VOICE') {
      final path = message['attachmentUrl']?.toString() ?? '';
      return VoiceMessageTile(
        url: Uri.parse(Api.instance.dio.options.baseUrl)
            .resolve(path)
            .toString(),
      );
    }
    return Text(message['body']?.toString() ?? '');
  }

  @override
  void dispose() {
    appCallSubscription?.cancel();
    AppCallSignaling.instance.setChatClosed(conversationId);
    channel?.sink.close();
    messageRefreshTimer?.cancel();
    voiceRecordingTimer?.cancel();
    callDurationTimer?.cancel();
    recorder.dispose();
    ringtonePlayer.dispose();
    _closeCall();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: callLabel == null
        ? AppBar(
            title: InkWell(
              onTap: _openOtherProfile,
              borderRadius: BorderRadius.circular(20),
              child: Row(
                children: [
                  _conversationAvatar(
                    widget.conversation['otherUserProfileImageUrl']?.toString(),
                    widget.conversation['otherUserName']?.toString(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.conversation['otherUserName']?.toString() ??
                          'Chat',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Start voice call',
                onPressed: blockedByMe || blockedYou ? null : startCall,
                icon: const Icon(Icons.call_outlined),
              ),
              PopupMenuButton<String>(
                tooltip: 'Person options',
                onSelected: (value) async {
                  final otherId = (widget.conversation['otherUserId'] as num?)
                      ?.toInt();
                  if (value == 'profile') {
                    await _openOtherProfile();
                  } else if (value == 'report' && otherId != null) {
                    await _reportPerson(
                      context,
                      otherId,
                      widget.conversation['otherUserName']?.toString() ??
                          'this person',
                      conversationId: conversationId,
                    );
                  }
                  if (value == 'block' || value == 'unblock')
                    await toggleBlock();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'profile',
                    child: ListTile(
                      leading: Icon(Icons.person_outline_rounded),
                      title: Text('View profile'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'report',
                    child: ListTile(
                      leading: Icon(Icons.flag_outlined),
                      title: Text('Report person'),
                    ),
                  ),
                  PopupMenuItem(
                    value: blockedByMe ? 'unblock' : 'block',
                    child: ListTile(
                      leading: Icon(
                        blockedByMe ? Icons.person_add_alt_1 : Icons.block,
                      ),
                      title: Text(
                        blockedByMe ? 'Unblock person' : 'Block person',
                      ),
                    ),
                  ),
                ],
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(44),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.conversation['donationTitle']?.toString() ??
                          'Listing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: (connected ? _appSuccess : _appWarning)
                            .withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              connected ? Icons.circle : Icons.sync_rounded,
                              size: 9,
                              color: connected ? _appSuccess : _appWarning,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              connected ? 'Connected' : 'Connecting…',
                              style: TextStyle(
                                fontSize: 10,
                                color: connected ? _appSuccess : _appWarning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : null,
    body: Stack(
      children: [
        Column(
          children: [
            if (widget.conversation['pickupLatitude'] is num &&
                widget.conversation['pickupLongitude'] is num)
              MaterialBanner(
                leading: const Icon(Icons.location_on_outlined),
                content: Text(
                  'Pickup location: ${widget.conversation['pickupAddress'] ?? widget.conversation['donationTitle'] ?? 'Donation'}',
                ),
                actions: [
                  TextButton(
                    onPressed: () => viewLocation(
                      (widget.conversation['pickupLatitude'] as num).toDouble(),
                      (widget.conversation['pickupLongitude'] as num)
                          .toDouble(),
                      widget.conversation['donationTitle']?.toString() ??
                          'Pickup location',
                    ),
                    child: const Text('View map'),
                  ),
                ],
              ),
            if (blockedByMe || blockedYou)
              MaterialBanner(
                leading: const Icon(Icons.block),
                content: Text(
                  blockedByMe
                      ? 'You blocked this person. Messaging is paused.'
                      : 'This person blocked you. Messaging is unavailable.',
                ),
                actions: [
                  if (blockedByMe)
                    TextButton(
                      onPressed: toggleBlock,
                      child: const Text('Unblock'),
                    ),
                ],
              ),
            if (error != null)
              MaterialBanner(
                content: Text(error!),
                actions: [
                  TextButton(onPressed: load, child: const Text('Retry')),
                ],
              ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                children: messages.asMap().entries.map((entry) {
                  final messageIndex = entry.key;
                  final m = entry.value;
                  final mine =
                      (m['senderId'] as num?)?.toInt() == Api.instance.userId;
                  final previousSenderId = messageIndex > 0
                      ? (messages[messageIndex - 1]['senderId'] as num?)
                            ?.toInt()
                      : null;
                  final startsSenderGroup =
                      messageIndex == 0 ||
                      previousSenderId != (m['senderId'] as num?)?.toInt() ||
                      _startsChatDay(messageIndex);
                  final nextSenderId = messageIndex + 1 < messages.length
                      ? (messages[messageIndex + 1]['senderId'] as num?)
                            ?.toInt()
                      : null;
                  final endsSenderGroup =
                      messageIndex + 1 == messages.length ||
                      nextSenderId != (m['senderId'] as num?)?.toInt() ||
                      _startsChatDay(messageIndex + 1);
                  final deleted = m['deleted'] == true;
                  final bubbleColor = deleted
                      ? _appSurface.withValues(alpha: .72)
                      : mine
                      ? _appPrimary
                      : _appSurface;
                  final bubbleBorder = deleted
                      ? _appMuted.withValues(alpha: .35)
                      : mine
                      ? _appPrimary
                      : _appOutline;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_startsChatDay(messageIndex))
                        Padding(
                          padding: EdgeInsets.only(
                            top: messageIndex == 0 ? 4 : 14,
                            bottom: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: _appOutline.withValues(alpha: .7),
                                  endIndent: 12,
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _appSurface,
                                  border: Border.all(
                                    color: _appOutline.withValues(alpha: .8),
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    _chatDayLabel(m),
                                    style: TextStyle(
                                      color: _appMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: _appOutline.withValues(alpha: .7),
                                  indent: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.only(
                          top: startsSenderGroup ? 5 : 1,
                          bottom: endsSenderGroup ? 5 : 1,
                        ),
                        child: Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * .84,
                            ),
                            child: GestureDetector(
                              onLongPress: () {
                                if (!deleted &&
                                    (mine || m['kind']?.toString() == 'TEXT')) {
                                  unawaited(_showMessageActions(m));
                                }
                              },
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: bubbleColor,
                                  border: Border.all(color: bubbleBorder),
                                  boxShadow: deleted
                                      ? const []
                                      : [
                                          BoxShadow(
                                            color: _appPrimary.withValues(
                                              alpha: mine ? .10 : .04,
                                            ),
                                            blurRadius: 13,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(
                                      mine || startsSenderGroup ? 20 : 7,
                                    ),
                                    topRight: Radius.circular(
                                      !mine || startsSenderGroup ? 20 : 7,
                                    ),
                                    bottomLeft: Radius.circular(
                                      mine || endsSenderGroup ? 20 : 7,
                                    ),
                                    bottomRight: Radius.circular(
                                      !mine || endsSenderGroup ? 20 : 7,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    10,
                                    11,
                                    8,
                                  ),
                                  child: DefaultTextStyle.merge(
                                    style: TextStyle(
                                      color: mine ? _appOnPrimary : _appText,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!mine &&
                                            !deleted &&
                                            startsSenderGroup)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 3,
                                            ),
                                            child: Text(
                                              m['senderName']?.toString() ??
                                                  'Participant',
                                              style: TextStyle(
                                                color: _appPrimary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        messageContent(m),
                                        const SizedBox(height: 3),
                                        Align(
                                          alignment: Alignment.bottomRight,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (m['edited'] == true &&
                                                  !deleted) ...[
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: _appPrimary
                                                        .withValues(alpha: .13),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          7,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Edited',
                                                    style: TextStyle(
                                                      color: _appPrimary,
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                              ],
                                              Text(
                                                _messageTime(m),
                                                style: TextStyle(
                                                  color: _appMuted,
                                                  fontSize: 10,
                                                ),
                                              ),
                                              if (mine && !deleted) ...[
                                                const SizedBox(width: 4),
                                                Icon(
                                                  m['readAt'] == null
                                                      ? Icons.check
                                                      : Icons.done_all,
                                                  size: 14,
                                                  color: m['readAt'] == null
                                                      ? _appText
                                                      : _appPrimary,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                decoration: BoxDecoration(
                  color: _appBackground,
                  border: Border(
                    top: BorderSide(color: _appOutline.withValues(alpha: .6)),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _appBackground.withValues(alpha: .4),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (recordingVoice)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            Icon(
                              Icons.fiber_manual_record,
                              color: _appError,
                              size: 14,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Recording  ${voiceRecordingDuration.inMinutes.toString().padLeft(2, '0')}:${voiceRecordingDuration.inSeconds.remainder(60).toString().padLeft(2, '0')}',
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: cancelVoiceRecording,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Discard'),
                            ),
                            FilledButton.icon(
                              onPressed: sendingVoice
                                  ? null
                                  : sendVoiceRecording,
                              icon: const Icon(Icons.send_rounded),
                              label: const Text('Send'),
                            ),
                          ],
                        ),
                      ),
                    if (!recordingVoice)
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Choose image from gallery',
                            onPressed: blockedByMe || blockedYou || sendingImage
                                ? null
                                : sendGalleryImage,
                            icon: sendingImage
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_outlined),
                          ),
                          IconButton(
                            tooltip: 'Record voice message',
                            onPressed: blockedByMe || blockedYou || sendingVoice
                                ? null
                                : toggleVoiceRecording,
                            icon: const Icon(Icons.mic_none_rounded),
                          ),
                          Expanded(
                            child: TextField(
                              controller: input,
                              onSubmitted: (_) => send(),
                              decoration: InputDecoration(
                                hintText: 'Message',
                                filled: true,
                                fillColor: _appSurface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(color: _appOutline),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(
                                    color: _appPrimary,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton.filled(
                            tooltip: 'Send message',
                            onPressed: connected && !blockedByMe && !blockedYou
                                ? send
                                : null,
                            style: IconButton.styleFrom(
                              backgroundColor: _appPrimary,
                              foregroundColor: _appOnPrimary,
                            ),
                            icon: const Icon(Icons.arrow_upward_rounded),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (callLabel != null) Positioned.fill(child: _callScreen()),
      ],
    ),
  );
}

class ChatImageTile extends StatefulWidget {
  const ChatImageTile({super.key, required this.url});
  final String url;
  @override
  State<ChatImageTile> createState() => _ChatImageTileState();
}

class _ChatImageTileState extends State<ChatImageTile> {
  late Future<String?> token;

  @override
  void initState() {
    super.initState();
    token = Api.storage.read(key: 'access_token');
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: token,
    builder: (context, snapshot) {
      if (!snapshot.hasData && !snapshot.hasError) {
        return const SizedBox(
          width: 220,
          height: 150,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final headers = snapshot.data == null
          ? null
          : {'Authorization': 'Bearer ${snapshot.data}'};
      Widget image({bool expanded = false}) => Image.network(
        widget.url,
        headers: headers,
        fit: expanded ? BoxFit.contain : BoxFit.cover,
        width: expanded ? null : 230,
        height: expanded ? null : 200,
        errorBuilder: (_, _, _) => const SizedBox(
          width: 220,
          height: 100,
          child: Center(child: Icon(Icons.broken_image_outlined, size: 32)),
        ),
      );
      return GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: Stack(
              children: [
                Center(child: InteractiveViewer(child: image(expanded: true))),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: image(),
        ),
      );
    },
  );
}

class VoiceMessageTile extends StatefulWidget {
  const VoiceMessageTile({super.key, required this.url});
  final String url;
  @override
  State<VoiceMessageTile> createState() => _VoiceMessageTileState();
}

class _VoiceMessageTileState extends State<VoiceMessageTile> {
  final player = AudioPlayer();
  bool failed = false;
  Future<void> toggle() async {
    try {
      if (player.playing) {
        await player.pause();
        return;
      }
      if (player.processingState == ProcessingState.idle ||
          player.processingState == ProcessingState.completed) {
        final token = await Api.storage.read(key: 'access_token');
        await player.setUrl(
          widget.url,
          headers: token == null ? {} : {'Authorization': 'Bearer $token'},
        );
      }
      await player.play();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        onPressed: failed ? null : toggle,
        icon: Icon(
          player.playing
              ? Icons.pause_circle_outline
              : Icons.play_circle_outline,
          size: 30,
        ),
      ),
      StreamBuilder<Duration?>(
        stream: player.durationStream,
        builder: (context, snapshot) => Text(
          failed
              ? 'Audio unavailable'
              : 'Voice message · ${snapshot.data?.inSeconds ?? 0}s',
        ),
      ),
    ],
  );
}

class PickedLocation {
  const PickedLocation({required this.point, this.address, this.city});
  final ll.LatLng point;
  final String? address;
  final String? city;
}

class GeocodedPlace {
  const GeocodedPlace({this.address, this.city});
  final String? address;
  final String? city;
}

class MapTilerMap {
  static const apiKey = String.fromEnvironment('MAPTILER_API_KEY');
  static bool get enabled => apiKey.isNotEmpty;

  static fmap.TileLayer get tileLayer => fmap.TileLayer(
    urlTemplate:
        'https://api.maptiler.com/maps/streets-v4/256/{z}/{x}/{y}.png?key=$apiKey',
    userAgentPackageName: 'edu.rdp.resource_distribution_app',
    maxNativeZoom: 20,
  );

  static Widget get attribution => const fmap.RichAttributionWidget(
    attributions: [
      fmap.TextSourceAttribution('© MapTiler © OpenStreetMap contributors'),
    ],
  );
}

class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({
    super.key,
    this.initialLocation,
    this.requireAddress = false,
  });
  final ll.LatLng? initialLocation;
  final bool requireAddress;
  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  static const fallback = ll.LatLng(24.8607, 67.0011);
  static const _searchUserAgent =
      'flutter_map (edu.rdp.resource_distribution_app)';
  final searchController = TextEditingController();
  final mapController = fmap.MapController();
  final geocodingClient = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: const {'User-Agent': _searchUserAgent},
    ),
  );
  List<Map<String, dynamic>> searchResults = [];
  bool searching = false;
  bool mapReady = false;
  bool locating = false;
  String? searchError;
  String? selectedAddress;
  String? selectedCity;
  bool resolvingAddress = false;
  late ll.LatLng selected = widget.initialLocation ?? fallback;
  late bool hasSelection = widget.initialLocation != null;

  @override
  void dispose() {
    searchController.dispose();
    geocodingClient.close();
    mapController.dispose();
    super.dispose();
  }

  Future<void> searchPlaces() async {
    final query = searchController.text.trim();
    if (query.length < 2) {
      setState(() {
        searchResults = [];
        searchError = 'Enter at least 2 characters to search.';
      });
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() {
      searching = true;
      searchError = null;
      searchResults = [];
    });
    try {
      final uri = Uri(
        scheme: 'https',
        host: 'api.maptiler.com',
        pathSegments: ['geocoding', '$query.json'],
        queryParameters: {
          'key': MapTilerMap.apiKey,
          'limit': '5',
          'autocomplete': 'true',
          'language': 'en',
          'proximity': '${selected.longitude},${selected.latitude}',
        },
      );
      final response = await geocodingClient.getUri(uri);
      final features = response.data is Map ? response.data['features'] : null;
      final results = features is List
          ? features.whereType<Map>().map(Map<String, dynamic>.from).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        searchResults = results;
        if (results.isEmpty) {
          searchError = 'No places found. Try another search.';
        }
      });
    } on DioException {
      if (!mounted) return;
      setState(() {
        searchError =
            'Location search failed. Check your connection and try again.';
      });
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  void choosePlace(Map<String, dynamic> feature) {
    final geometry = feature['geometry'];
    final coordinates = geometry is Map ? geometry['coordinates'] : null;
    if (coordinates is! List || coordinates.length < 2) return;
    final longitude = coordinates[0];
    final latitude = coordinates[1];
    if (longitude is! num || latitude is! num) return;
    final point = ll.LatLng(latitude.toDouble(), longitude.toDouble());
    setState(() {
      selected = point;
      hasSelection = true;
      searchResults = [];
      searchError = null;
      selectedAddress =
          feature['place_name']?.toString() ?? feature['text']?.toString();
      selectedCity = _cityFromFeature(feature);
      searchController.text = selectedAddress ?? '';
    });
    if (mapReady) mapController.move(point, 15);
  }

  String? _cityFromFeature(Map feature) {
    final types = (feature['place_type'] as List? ?? [])
        .map((type) => type.toString().toLowerCase())
        .toSet();
    if (types.any(
      (type) =>
          type == 'city' ||
          type == 'locality' ||
          type == 'municipality' ||
          type == 'joint_municipality' ||
          type == 'place',
    )) {
      final name = feature['text']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    }

    final contextItems = feature['context'];
    if (contextItems is! List) return null;
    // For address results, prefer locality/subregion over neighborhood-level
    // place names (for example, Lahore over G.O.R.).
    const preferred = [
      'locality.',
      'subregion.',
      'city.',
      'place.',
      'joint_municipality.',
      'county.',
    ];
    for (final prefix in preferred) {
      for (final item in contextItems.whereType<Map>()) {
        if (item['id']?.toString().startsWith(prefix) != true) continue;
        final name = item['text']?.toString().trim();
        if (name != null && name.isNotEmpty) return name;
      }
    }
    return null;
  }

  Future<GeocodedPlace?> reverseGeocode(ll.LatLng point) async {
    final uri = Uri(
      scheme: 'https',
      host: 'api.maptiler.com',
      pathSegments: ['geocoding', '${point.longitude},${point.latitude}.json'],
      queryParameters: {
        'key': MapTilerMap.apiKey,
        'limit': '1',
        'language': 'en',
      },
    );
    final response = await geocodingClient.getUri(uri);
    final features = response.data is Map ? response.data['features'] : null;
    if (features is! List || features.isEmpty || features.first is! Map) {
      return null;
    }
    final feature = Map<String, dynamic>.from(features.first as Map);
    final name = feature['place_name']?.toString().trim();
    final text = feature['text']?.toString().trim();
    return GeocodedPlace(
      address: name?.isNotEmpty == true ? name : text,
      city: _cityFromFeature(feature),
    );
  }

  Future<void> useCurrentLocation() async {
    if (locating) return;
    setState(() {
      locating = true;
      searchError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on location services and try again.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Allow location access to use your current location.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final point = ll.LatLng(position.latitude, position.longitude);
      GeocodedPlace? place;
      if (widget.requireAddress) {
        try {
          place = await reverseGeocode(point);
        } on DioException {
          place = null;
        }
      }
      if (!mounted) return;
      setState(() {
        selected = point;
        hasSelection = true;
        selectedAddress = place?.address;
        selectedCity = place?.city;
        searchController.text = place?.address ?? '';
      });
      if (mapReady) mapController.move(point, 16);
      if (widget.requireAddress &&
          (place?.address == null || place!.address!.isEmpty)) {
        setState(() {
          searchError = 'Your location is selected. Search for a nearby address if reverse lookup is unavailable.';
        });
      }
    } on Exception catch (e) {
      if (mounted)
        setState(
          () => searchError = e.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> useSelectedLocation() async {
    if (resolvingAddress) return;
    var address = selectedAddress;
    var city = selectedCity;
    if (address == null || address.isEmpty) {
      if (!widget.requireAddress) {
        Navigator.pop(context, PickedLocation(point: selected, city: city));
        return;
      }
      setState(() {
        resolvingAddress = true;
        searchError = null;
      });
      try {
        final place = await reverseGeocode(selected);
        address = place?.address;
        city = place?.city;
      } on DioException {
        address = null;
      } finally {
        if (mounted) setState(() => resolvingAddress = false);
      }
    }
    if (!mounted) return;
    if (address == null || address.isEmpty) {
      setState(() {
        searchError = 'Could not find an address for this point. Search for a place or tap a nearby street.';
      });
      return;
    }
    Navigator.pop(
      context,
      PickedLocation(point: selected, address: address, city: city),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Choose pickup point'),
    content: SizedBox(
      width: 520,
      height: 470,
      child: Column(
        children: [
          TextField(
            controller: searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => searchPlaces(),
            decoration: InputDecoration(
              hintText: 'Search for a city, area, or address',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      tooltip: 'Search places',
                      onPressed: searchPlaces,
                      icon: const Icon(Icons.arrow_forward),
                    ),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: locating ? null : useCurrentLocation,
              icon: locating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: Text(locating ? 'Finding location…' : 'Use my location'),
            ),
          ),
          if (searchResults.isNotEmpty)
            SizedBox(
              height: searchResults.length > 1 ? 108 : 56,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: searchResults.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final result = searchResults[index];
                  final label =
                      result['place_name']?.toString() ??
                      result['text']?.toString() ??
                      'Unknown place';
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => choosePlace(result),
                  );
                },
              ),
            )
          else if (searchError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                searchError!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              'Choose a result or tap a spot on the map. Search by MapTiler.',
            ),
          ),
          Expanded(
            child: fmap.FlutterMap(
              mapController: mapController,
              options: fmap.MapOptions(
                initialCenter: selected,
                initialZoom: 13,
                onMapReady: () {
                  mapReady = true;
                },
                onTap: (_, point) => setState(() {
                  selected = point;
                  selectedAddress = null;
                  selectedCity = null;
                  searchController.clear();
                  searchError = null;
                  hasSelection = true;
                }),
              ),
              children: [
                MapTilerMap.tileLayer,
                fmap.MarkerLayer(
                  markers: [
                    fmap.Marker(
                      point: selected,
                      width: 44,
                      height: 48,
                      child: Icon(
                        Icons.location_pin,
                        color: _appPrimary,
                        size: 44,
                      ),
                    ),
                  ],
                ),
                MapTilerMap.attribution,
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: hasSelection && !resolvingAddress
            ? useSelectedLocation
            : null,
        child: Text(
          resolvingAddress ? 'Finding address…' : 'Use this location',
        ),
      ),
    ],
  );
}

class DonationRoutePage extends StatefulWidget {
  const DonationRoutePage({super.key, required this.request});
  final Map<String, dynamic> request;

  @override
  State<DonationRoutePage> createState() => _DonationRoutePageState();
}

class _DonationRoutePageState extends State<DonationRoutePage> {
  final mapController = fmap.MapController();
  StreamSubscription<Position>? positionSubscription;
  bool mapReady = false;
  bool followCurrentLocation = false;
  ll.LatLng? origin;
  List<ll.LatLng> routePoints = [];
  List<Map<String, dynamic>> routeOptions = [];
  int selectedRouteIndex = 0;
  String profile = 'pedestrian';
  double? distanceKm;
  int? durationSeconds;
  String? error;
  bool loading = true;

  ll.LatLng get destination => ll.LatLng(
    (widget.request['pickupLatitude'] as num).toDouble(),
    (widget.request['pickupLongitude'] as num).toDouble(),
  );

  @override
  void initState() {
    super.initState();
    loadRoute();
  }

  @override
  void dispose() {
    positionSubscription?.cancel();
    mapController.dispose();
    super.dispose();
  }

  Future<void> loadRoute() async {
    setState(() {
      loading = true;
      error = null;
      routePoints = [];
      routeOptions = [];
      selectedRouteIndex = 0;
    });
    try {
      if (!MapTilerMap.enabled) {
        throw Exception('MapTiler API key is not configured in this build.');
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on location services to get directions.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Allow location access to get directions to pickup.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final start = ll.LatLng(position.latitude, position.longitude);
      if (mounted) setState(() => origin = start);
      final client = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      try {
        final uri = Uri.https('api.maptiler.com', '/routing/v1/directions', {
          'key': MapTilerMap.apiKey,
        });
        final response = await client.postUri(
          uri,
          data: {
            'profile': profile,
            'locations': [
              {'lon': start.longitude, 'lat': start.latitude},
              {'lon': destination.longitude, 'lat': destination.latitude},
            ],
            if (profile == 'car') 'profileOptions': {'mode': 'shortest'},
            'response': {
              'language': 'en',
              'units': 'km',
              'alternates': 2,
              'additionalData': {'detailLevel': 'legs'},
            },
          },
        );
        final route = response.data is Map ? response.data['route'] : null;
        final alternatives = response.data is Map
            ? response.data['alternates']
            : null;
        final candidates = <dynamic>[
          route,
          if (alternatives is List) ...alternatives,
        ];
        final options = candidates
            .whereType<Map>()
            .map((candidate) => _decodeRouteOption(candidate))
            .where((option) => (option['points'] as List<ll.LatLng>).length > 1)
            .toList();
        if (options.isEmpty) {
          throw Exception(
            'MapTiler returned no route for your current position and this pickup. Try driving mode or move closer to a mapped road.',
          );
        }
        final points = options.first['points'] as List<ll.LatLng>;
        final summary = options.first['summary'];
        if (!mounted) return;
        setState(() {
          origin = start;
          routePoints = points;
          routeOptions = options;
          selectedRouteIndex = 0;
          distanceKm = (summary is Map && summary['totalLength'] is num)
              ? (summary['totalLength'] as num).toDouble()
              : null;
          durationSeconds = (summary is Map && summary['totalTime'] is num)
              ? (summary['totalTime'] as num).round()
              : null;
        });
        if (mapReady) _fitRoute();
        _startLiveLocation();
      } finally {
        client.close();
      }
    } on DioException catch (e) {
      if (mounted) {
        final responseData = e.response?.data;
        final apiMessage = responseData is Map
            ? (responseData['message'] ?? responseData['error'])?.toString()
            : null;
        setState(
          () => error = e.response?.statusCode == 403
              ? 'MapTiler routing is unavailable for this API key or plan.'
              : apiMessage != null && apiMessage.isNotEmpty
              ? 'MapTiler: $apiMessage'
              : 'Could not load the route. Check your connection and try again.',
        );
      }
    } on Exception catch (e) {
      if (mounted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _startLiveLocation() {
    positionSubscription?.cancel();
    positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: profile == 'pedestrian' ? 4 : 8,
          ),
        ).listen(
          (position) {
            if (!mounted) return;
            setState(() {
              origin = ll.LatLng(position.latitude, position.longitude);
            });
            if (followCurrentLocation) _followPosition();
          },
          onError: (_) {
            if (mounted) {
              setState(
                () => error =
                    'Live location stopped. Check location permission and GPS.',
              );
            }
          },
        );
  }

  void _followPosition() {
    if (!mapReady || origin == null) return;
    followCurrentLocation = true;
    mapController.move(origin!, profile == 'pedestrian' ? 17 : 16);
  }

  Map<String, dynamic> _decodeRouteOption(Map candidate) {
    final points = <ll.LatLng>[];
    final geometry = candidate['geometry'];
    if (geometry is List) {
      points.addAll(_routePointsFromCoordinates(geometry));
    } else if (geometry is String) {
      points.addAll(_decodeRoutePolyline(geometry));
    }
    final legs = candidate['legs'];
    if (points.isEmpty && legs is List) {
      for (final leg in legs.whereType<Map>()) {
        final legGeometry = leg['geometry'];
        if (legGeometry is List) {
          points.addAll(_routePointsFromCoordinates(legGeometry));
        } else if (legGeometry is String) {
          points.addAll(_decodeRoutePolyline(legGeometry));
        }
      }
    }
    return {'points': points, 'summary': candidate['summary']};
  }

  void _selectRoute(int index) {
    if (index < 0 || index >= routeOptions.length) return;
    setState(() {
      selectedRouteIndex = index;
      routePoints = routeOptions[index]['points'] as List<ll.LatLng>;
      final summary = routeOptions[index]['summary'];
      distanceKm = summary is Map && summary['totalLength'] is num
          ? (summary['totalLength'] as num).toDouble()
          : null;
      durationSeconds = summary is Map && summary['totalTime'] is num
          ? (summary['totalTime'] as num).round()
          : null;
    });
    if (mapReady) _fitRoute();
  }

  List<ll.LatLng> _routePointsFromCoordinates(List<dynamic> coordinates) =>
      coordinates
          .whereType<List>()
          .where(
            (point) => point.length >= 2 && point[0] is num && point[1] is num,
          )
          .map(
            (point) => ll.LatLng(
              (point[1] as num).toDouble(),
              (point[0] as num).toDouble(),
            ),
          )
          .toList();

  List<ll.LatLng> _decodeRoutePolyline(String encoded) {
    final points = <ll.LatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    int readDelta() {
      var result = 0;
      var shift = 0;
      var chunk = 0;
      do {
        if (index >= encoded.length || shift > 30) {
          throw const FormatException('Invalid encoded route geometry.');
        }
        chunk = encoded.codeUnitAt(index++) - 63;
        if (chunk < 0 || chunk > 63) {
          throw const FormatException('Invalid encoded route geometry.');
        }
        result |= (chunk & 0x1f) << shift;
        shift += 5;
      } while (chunk >= 0x20);
      return (result & 1) == 1 ? ~(result >> 1) : result >> 1;
    }

    while (index < encoded.length) {
      latitude += readDelta();
      longitude += readDelta();
      // MapTiler Directions encodes route geometry at polyline precision 6.
      // Decoding at precision 5 shifts the route roughly ten times too far
      // from its real coordinates and makes the camera fit the wrong region.
      points.add(ll.LatLng(latitude / 1e6, longitude / 1e6));
    }
    return points;
  }

  void _fitRoute() {
    if (!mapReady || routePoints.isEmpty) return;
    mapController.fitCamera(
      fmap.CameraFit.coordinates(
        coordinates: routePoints,
        padding: const EdgeInsets.all(64),
        maxZoom: 15,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validDestination =
        widget.request['pickupLatitude'] is num &&
        widget.request['pickupLongitude'] is num;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Route to pickup'),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: profile,
              onChanged: loading
                  ? null
                  : (v) {
                      if (v != null) setState(() => profile = v);
                      loadRoute();
                    },
              items: const [
                DropdownMenuItem(value: 'pedestrian', child: Text('Walk')),
                DropdownMenuItem(value: 'car', child: Text('Drive')),
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: !validDestination
          ? const Center(child: Text('This listing has no pickup map pin.'))
          : Stack(
              children: [
                fmap.FlutterMap(
                  mapController: mapController,
                  options: fmap.MapOptions(
                    initialCenter: destination,
                    initialZoom: 13,
                    onMapReady: () {
                      mapReady = true;
                      _fitRoute();
                    },
                  ),
                  children: [
                    MapTilerMap.tileLayer,
                    if (routeOptions.isNotEmpty)
                      fmap.PolylineLayer(
                        polylines: [
                          for (var i = 0; i < routeOptions.length; i++)
                            if (i != selectedRouteIndex &&
                                (routeOptions[i]['points'] as List<ll.LatLng>)
                                        .length >
                                    1)
                              fmap.Polyline(
                                points:
                                    routeOptions[i]['points']
                                        as List<ll.LatLng>,
                                strokeWidth: 5,
                                color: _appPrimary.withValues(alpha: .65),
                                borderStrokeWidth: 1,
                                borderColor: Colors.white,
                              ),
                          if (routePoints.length > 1)
                            fmap.Polyline(
                              points: routePoints,
                              strokeWidth: 7,
                              color: _appPrimary,
                              borderStrokeWidth: 2,
                              borderColor: Colors.white,
                            ),
                        ],
                      ),
                    fmap.MarkerLayer(
                      markers: [
                        if (origin != null)
                          fmap.Marker(
                            point: origin!,
                            width: 42,
                            height: 42,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _appPrimary,
                                  width: 3,
                                ),
                              ),
                              child: Icon(
                                Icons.navigation_rounded,
                                color: _appPrimary,
                                size: 23,
                              ),
                            ),
                          ),
                        fmap.Marker(
                          point: destination,
                          width: 44,
                          height: 48,
                          child: Icon(
                            Icons.location_pin,
                            color: _appError,
                            size: 44,
                          ),
                        ),
                      ],
                    ),
                    MapTilerMap.attribution,
                  ],
                ),
                Positioned(
                  right: 14,
                  bottom: 220,
                  child: FloatingActionButton.small(
                    heroTag: 'route_recenter',
                    onPressed: _followPosition,
                    child: const Icon(Icons.my_location_rounded),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Card(
                    margin: EdgeInsets.zero,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                      child: loading
                          ? const Row(
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(width: 14),
                                Expanded(child: Text('Finding your route…')),
                              ],
                            )
                          : error != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(error!),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: loadRoute,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Retry'),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.location_on_rounded,
                                      color: _appError,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        widget.request['pickupAddress']
                                                ?.toString() ??
                                            'Pickup location',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Center on my location',
                                      onPressed: _followPosition,
                                      icon: const Icon(
                                        Icons.my_location_rounded,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 92,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: routeOptions.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 10),
                                    itemBuilder: (context, index) {
                                      final option = routeOptions[index];
                                      final summary = option['summary'];
                                      final km =
                                          summary is Map &&
                                              summary['totalLength'] is num
                                          ? (summary['totalLength'] as num)
                                                .toDouble()
                                          : null;
                                      final seconds =
                                          summary is Map &&
                                              summary['totalTime'] is num
                                          ? (summary['totalTime'] as num)
                                                .round()
                                          : null;
                                      final selected =
                                          index == selectedRouteIndex;
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => _selectRoute(index),
                                        child: Container(
                                          width: 150,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? _appPrimary
                                                : Theme.of(context)
                                                      .colorScheme
                                                      .surfaceContainerHighest,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: selected
                                                  ? _appPrimary
                                                  : Colors.transparent,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'Route ${index + 1}',
                                                style: TextStyle(
                                                  color: selected
                                                      ? _appOnPrimary
                                                      : Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              Row(
                                                children: [
                                                  Icon(
                                                    profile == 'car'
                                                        ? Icons
                                                              .directions_car_rounded
                                                        : Icons
                                                              .directions_walk_rounded,
                                                    size: 19,
                                                    color: selected
                                                        ? _appOnPrimary
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    seconds == null
                                                        ? 'Time unavailable'
                                                        : '${(seconds / 60).ceil()} min',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: selected
                                                          ? _appOnPrimary
                                                          : null,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                km == null
                                                    ? 'Distance unavailable'
                                                    : '${km.toStringAsFixed(1)} km',
                                                style: TextStyle(
                                                  color: selected
                                                      ? _appOnPrimary
                                                            .withValues(
                                                              alpha: .72,
                                                            )
                                                      : Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${profile == 'car' ? 'Driving' : 'Walking'} · Live location updates on',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class DonationBrowseMap extends StatelessWidget {
  const DonationBrowseMap({super.key, required this.items, this.onShowList});
  final List<Map<String, dynamic>> items;
  final VoidCallback? onShowList;
  @override
  Widget build(BuildContext context) {
    final points = items
        .map(
          (item) => ll.LatLng(
            (item['latitude'] as num).toDouble(),
            (item['longitude'] as num).toDouble(),
          ),
        )
        .toList();
    return Stack(
      children: [
        fmap.FlutterMap(
          options: fmap.MapOptions(
            initialCenter: points.first,
            initialZoom: 11,
            initialCameraFit: points.length > 1
                ? fmap.CameraFit.coordinates(
                    coordinates: points,
                    padding: const EdgeInsets.all(64),
                    maxZoom: 12,
                  )
                : null,
          ),
          children: [
            MapTilerMap.tileLayer,
            fmap.MarkerLayer(
              markers: List.generate(items.length, (index) {
                final item = items[index];
                return fmap.Marker(
                  point: points[index],
                  width: 48,
                  height: 52,
                  child: Tooltip(
                    message:
                        '${item['title'] ?? 'Resource'} · ${item['city'] ?? ''}',
                    child: Material(
                      color: _appPrimary,
                      elevation: 5,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _showItem(context, item),
                        child: Icon(
                          Icons.volunteer_activism_rounded,
                          color: _appOnPrimary,
                          size: 23,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            MapTilerMap.attribution,
          ],
        ),
        Positioned(
          top: 14,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xee11191d),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _appOutline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.place_rounded, size: 16, color: _appPrimary),
                const SizedBox(width: 6),
                Text(
                  '${items.length} nearby ${items.length == 1 ? 'item' : 'items'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onShowList != null)
          Positioned(
            right: 16,
            bottom: 22,
            child: FilledButton.icon(
              onPressed: onShowList,
              icon: const Icon(Icons.view_list_rounded),
              label: const Text('Show list'),
              style: FilledButton.styleFrom(elevation: 7),
            ),
          ),
      ],
    );
  }

  void _showItem(BuildContext context, Map<String, dynamic> item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _appBackground,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .82,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
            child: DonationCard(item: item),
          ),
        ),
      ),
    );
  }
}

class DonationMap extends StatelessWidget {
  const DonationMap({super.key, required this.item});
  final Map<String, dynamic> item;
  static bool get enabled => MapTilerMap.enabled;
  @override
  Widget build(BuildContext context) {
    final point = ll.LatLng(
      (item['latitude'] as num).toDouble(),
      (item['longitude'] as num).toDouble(),
    );
    return AlertDialog(
      title: Text(item['title']?.toString() ?? 'Pickup location'),
      content: SizedBox(
        width: 500,
        height: 380,
        child: enabled
            ? fmap.FlutterMap(
                options: fmap.MapOptions(initialCenter: point, initialZoom: 14),
                children: [
                  MapTilerMap.tileLayer,
                  fmap.MarkerLayer(
                    markers: [
                      fmap.Marker(
                        point: point,
                        width: 44,
                        height: 48,
                        child: Icon(
                          Icons.location_pin,
                          color: _appPrimary,
                          size: 44,
                        ),
                      ),
                    ],
                  ),
                  MapTilerMap.attribution,
                ],
              )
            : Center(
                child: Text(
                  '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _RequestJourney extends StatelessWidget {
  const _RequestJourney({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final completedSteps = status == 'PENDING'
        ? 1
        : status == 'ACCEPTED'
        ? 2
        : 3;
    final labels = ['Requested', 'Accepted', 'Received'];
    return Row(
      children: List.generate(labels.length, (index) {
        final reached = index < completedSteps;
        return Expanded(
          child: Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: reached ? _appPrimary : _appSurface,
                      border: Border.all(
                        color: reached ? _appPrimary : _appOutline,
                      ),
                    ),
                    child: reached
                        ? Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: _appOnPrimary,
                          )
                        : null,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    labels[index],
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: reached ? _appText : _appMuted,
                    ),
                  ),
                ],
              ),
              if (index < labels.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.only(
                      left: 5,
                      right: 5,
                      bottom: 17,
                    ),
                    color: completedSteps > index + 1
                        ? _appPrimary
                        : _appOutline,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

class _RequestStatCard extends StatelessWidget {
  const _RequestStatCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
  });
  final String label;
  final int count;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(11, 11, 8, 10),
    decoration: BoxDecoration(
      color: _appSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _appOutline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: color),
            const Spacer(),
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _appMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class RequestList extends StatefulWidget {
  const RequestList({super.key, required this.incoming});
  final bool incoming;
  @override
  State<RequestList> createState() => _RequestListState();
}

class _RequestListState extends State<RequestList> {
  late Future<dynamic> future;
  final Set<dynamic> busyRequests = {};
  String statusFilter = 'ALL';
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async => (await Api.instance.dio.get(
    widget.incoming ? '/requests/incoming' : '/requests/mine',
  )).data;
  Future<void> refresh() async {
    setState(() => future = load());
    await future;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (c, s) {
      if (s.hasError) {
        return ErrorPane(onRetry: () => setState(() => future = load()));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final allRows = (s.data as List)
          .map((x) => Map<String, dynamic>.from(x as Map))
          .toList();
      final rows = statusFilter == 'ALL'
          ? allRows
          : allRows.where((r) => r['status'] == statusFilter).toList();
      if (allRows.isEmpty) {
        return const EmptyPane(
          title: 'No requests',
          subtitle: 'Requests appear here.',
        );
      }
      return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
          children: [
            _AdminSectionHeading(
              title: widget.incoming ? 'Requests' : 'My requests',
              subtitle: widget.incoming
                  ? 'Review people requesting your donations.'
                  : 'Track requests through pickup.',
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _RequestStatCard(
                    label: widget.incoming ? 'To review' : 'Waiting',
                    count: allRows
                        .where((r) => r['status'] == 'PENDING')
                        .length,
                    icon: Icons.hourglass_top_rounded,
                    color: _appWarning,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RequestStatCard(
                    label: 'In progress',
                    count: allRows
                        .where((r) => r['status'] == 'ACCEPTED')
                        .length,
                    icon: Icons.local_shipping_outlined,
                    color: _appPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RequestStatCard(
                    label: 'Completed',
                    count: allRows
                        .where((r) => r['status'] == 'COMPLETED')
                        .length,
                    icon: Icons.task_alt_rounded,
                    color: _appSuccess,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Your activity',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    [
                          'ALL',
                          'PENDING',
                          'ACCEPTED',
                          'COMPLETED',
                          'CANCELLED',
                          'REJECTED',
                        ]
                        .map(
                          (v) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                v == 'ALL'
                                    ? 'All'
                                    : v == 'ACCEPTED'
                                    ? 'Accepted / ongoing'
                                    : pretty(v),
                              ),
                              selected: statusFilter == v,
                              onSelected: (_) =>
                                  setState(() => statusFilter = v),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            if (rows.isEmpty)
              const EmptyPane(
                title: 'No matching requests',
                subtitle: 'Choose another status filter.',
              ),
            ...rows.map((x) {
              final r = Map<String, dynamic>.from(x);
              final status = r['status'];
              final imagePaths = (r['donationImageUrls'] as List? ?? const [])
                  .whereType<String>()
                  .where((path) => path.isNotEmpty)
                  .toList();
              final imageUrl = imagePaths.isEmpty
                  ? null
                  : Uri.parse(Api.instance.dio.options.baseUrl)
                        .resolve(imagePaths.first)
                        .toString();
              Widget requestThumbnail() {
                Widget fallback() => Container(
                  width: 54,
                  height: 54,
                  color: _appPrimaryContainer,
                  child: Icon(
                    Icons.volunteer_activism_rounded,
                    color: _appPrimary,
                  ),
                );
                if (imageUrl == null) return fallback();
                return Image.network(
                  imageUrl,
                  width: 54,
                  height: 54,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback(),
                );
              }

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: requestThumbnail(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              r['donationTitle'] ?? 'Donation',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 16,
                            color: _appMuted,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: InkWell(
                              onTap: () => openProfile(
                                widget.incoming
                                    ? r['recipientId']
                                    : r['donorId'],
                              ),
                              child: Text(
                                '${widget.incoming ? (r['recipientName'] ?? 'Recipient') : (r['donorName'] ?? 'Donor')} · ${r['quantity'] ?? 1} item(s)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _appMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _requestStatusBadge(status?.toString() ?? 'PENDING'),
                        ],
                      ),
                      if (status == 'PENDING' ||
                          status == 'ACCEPTED' ||
                          status == 'COMPLETED') ...[
                        const SizedBox(height: 15),
                        _RequestJourney(status: status.toString()),
                      ],
                      if (status == 'ACCEPTED' &&
                          (r['pickupAddress']?.toString().isNotEmpty ??
                              false)) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _appSurface,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                color: _appPrimary,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  r['pickupAddress'].toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _appText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (status == 'PENDING' && widget.incoming)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: busyRequests.contains(r['id'])
                                    ? null
                                    : () => decide(r['id'], 'REJECTED'),
                                icon: const Icon(Icons.close_rounded),
                                label: const Text('Decline'),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: busyRequests.contains(r['id'])
                                    ? null
                                    : () => decide(r['id'], 'ACCEPTED'),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Accept request'),
                              ),
                            ),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (!widget.incoming &&
                                status == 'ACCEPTED' &&
                                r['pickupLatitude'] is num &&
                                r['pickupLongitude'] is num)
                              FilledButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        DonationRoutePage(request: r),
                                  ),
                                ),
                                icon: const Icon(Icons.directions_rounded),
                                label: const Text('Directions'),
                              ),
                            if (status == 'ACCEPTED' || status == 'COMPLETED')
                              OutlinedButton.icon(
                                onPressed: () => openChat(context, r['id']),
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                ),
                                label: const Text('Message'),
                              ),
                            if (widget.incoming && status == 'ACCEPTED')
                              FilledButton.icon(
                                onPressed: () => complete(r['id']),
                                icon: const Icon(Icons.done_all_rounded),
                                label: const Text('Mark picked up'),
                              ),
                            if (status == 'COMPLETED' &&
                                !(widget.incoming
                                    ? r['donorReviewed'] == true
                                    : r['recipientReviewed'] == true))
                              OutlinedButton.icon(
                                onPressed: () => rate(context, r['id']),
                                icon: const Icon(Icons.star_outline_rounded),
                                label: Text(
                                  widget.incoming
                                      ? 'Rate recipient'
                                      : 'Rate donor',
                                ),
                              ),
                            if (status == 'PENDING' && !widget.incoming)
                              TextButton.icon(
                                onPressed: busyRequests.contains(r['id'])
                                    ? null
                                    : () => cancel(r['id']),
                                icon: const Icon(Icons.cancel_outlined),
                                label: const Text('Cancel request'),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    },
  );
  Future<void> decide(dynamic id, String status) async {
    await _requestAction(
      id,
      () => Api.instance.dio.patch(
        '/requests/$id/decision',
        data: {'status': status},
      ),
      status == 'ACCEPTED' ? 'Request accepted.' : 'Request rejected.',
    );
  }

  Future<void> complete(dynamic id) async {
    await _requestAction(
      id,
      () => Api.instance.dio.patch('/requests/$id/complete'),
      'Pickup marked complete.',
    );
  }

  Future<void> cancel(dynamic id) => _requestAction(
    id,
    () => Api.instance.dio.patch('/requests/$id/cancel'),
    'Request cancelled.',
  );
  Future<void> _requestAction(
    dynamic id,
    Future<dynamic> Function() action,
    String message,
  ) async {
    setState(() => busyRequests.add(id));
    try {
      await action();
      await refresh();
      if (mounted) snack(context, message);
    } on DioException catch (e) {
      if (mounted)
        snack(
          context,
          e.response?.data is Map
              ? e.response?.data['message']?.toString() ??
                    'Request action failed.'
              : 'Request action failed.',
        );
    } finally {
      if (mounted) setState(() => busyRequests.remove(id));
    }
  }

  Future<void> openChat(BuildContext context, dynamic requestId) async {
    try {
      final response = await Api.instance.dio.post(
        '/requests/$requestId/conversation',
      );
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatPage(
              conversation: Map<String, dynamic>.from(response.data),
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (context.mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ?? 'Chat is unavailable.',
        );
      }
    }
  }

  Future<void> openProfile(dynamic userId) async {
    if (userId is! int) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PublicProfilePage(userId: userId)),
    );
  }

  Future<void> rate(BuildContext context, dynamic requestId) async {
    var score = 5;
    final review = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(widget.incoming ? 'Review recipient' : 'Review donor'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<int>(
                value: score,
                items: List.generate(5, (i) => 5 - i)
                    .map(
                      (n) =>
                          DropdownMenuItem(value: n, child: Text('$n stars')),
                    )
                    .toList(),
                onChanged: (v) => update(() => score = v ?? score),
              ),
              TextField(
                controller: review,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Optional review'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Submit rating'),
            ),
          ],
        ),
      ),
    );
    if (submit != true) return;
    try {
      await Api.instance.dio.post(
        '/requests/$requestId/rating',
        data: {'score': score, 'review': review.text},
      );
      await refresh();
      if (context.mounted) snack(context, 'Thank you for your review.');
    } on DioException catch (e) {
      if (context.mounted) {
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not submit your rating.',
        );
      }
    }
  }
}

Widget _conversationAvatar(String? path, String? name, {double radius = 20}) {
  final url = path == null || path.isEmpty
      ? null
      : Uri.parse(Api.instance.dio.options.baseUrl).resolve(path).toString();
  return CircleAvatar(
    radius: radius,
    backgroundImage: url == null ? null : NetworkImage(url),
    child: url == null
        ? Text(name != null && name.isNotEmpty ? name[0].toUpperCase() : '?')
        : null,
  );
}

class ConversationsPage extends StatefulWidget {
  const ConversationsPage({super.key});
  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  late Future<dynamic> future;
  Timer? refreshTimer;
  final search = TextEditingController();
  bool unreadOnly = false;

  @override
  void initState() {
    super.initState();
    future = load();
    refreshTimer = Timer.periodic(const Duration(seconds: 6), (_) => refresh());
  }

  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/conversations')).data;

  void refresh() {
    if (!mounted) return;
    setState(() => future = load());
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      final allConversations = snapshot.data is List
          ? (snapshot.data as List)
                .map((raw) => Map<String, dynamic>.from(raw as Map))
                .toList()
          : <Map<String, dynamic>>[];
      allConversations.sort((a, b) {
        final aDate = DateTime.tryParse(
          (a['lastMessageAt'] ?? a['createdAt'])?.toString() ?? '',
        );
        final bDate = DateTime.tryParse(
          (b['lastMessageAt'] ?? b['createdAt'])?.toString() ?? '',
        );
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });
      final unreadTotal = allConversations.fold<int>(
        0,
        (sum, row) => sum + ((row['unreadCount'] as num?)?.toInt() ?? 0),
      );
      final unreadThreads = allConversations
          .where((row) => (row['unreadCount'] as num?)?.toInt() != 0)
          .length;
      final query = search.text.trim().toLowerCase();
      final conversations = allConversations.where((row) {
        if (unreadOnly && (row['unreadCount'] as num?)?.toInt() == 0) {
          return false;
        }
        if (query.isEmpty) return true;
        final content = [
          row['otherUserName'],
          row['donationTitle'],
          row['lastMessage'],
        ].whereType<Object>().join(' ').toLowerCase();
        return content.contains(query);
      }).toList();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your conversations',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.4,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Keep the good things moving.',
                            style: TextStyle(color: _appMuted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _appPrimaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.mark_chat_unread_rounded,
                            size: 15,
                            color: _appPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$unreadTotal unread',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _appPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search people, listings, messages',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              search.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _inboxFilter(
                      'All messages',
                      false,
                      allConversations.length,
                    ),
                    const SizedBox(width: 8),
                    _inboxFilter('Unread', true, unreadThreads),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: snapshot.hasError
                ? ErrorPane(onRetry: refresh)
                : !snapshot.hasData
                ? const Center(child: CircularProgressIndicator())
                : conversations.isEmpty
                ? EmptyPane(
                    title: allConversations.isEmpty
                        ? 'No messages yet'
                        : 'No conversations match',
                    subtitle: allConversations.isEmpty
                        ? 'Open a listing and message its donor to start a conversation.'
                        : 'Try another search or switch back to all messages.',
                  )
                : RefreshIndicator(
                    onRefresh: () async => refresh(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      itemCount: conversations.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final conversation = conversations[index];
                        final unread =
                            (conversation['unreadCount'] as num?)?.toInt() ?? 0;
                        final lastMessage = conversation['lastMessage']
                            ?.toString();
                        final kind = conversation['lastMessageKind']
                            ?.toString();
                        final preview =
                            conversation['lastMessageDeleted'] == true
                            ? 'This message was deleted'
                            : kind == 'VOICE'
                            ? 'Voice message'
                            : lastMessage?.isNotEmpty == true
                            ? lastMessage!
                            : 'Start a conversation';
                        final previewIcon =
                            conversation['lastMessageDeleted'] == true
                            ? Icons.delete_outline_rounded
                            : kind == 'VOICE'
                            ? Icons.mic_none_rounded
                            : kind == 'IMAGE'
                            ? Icons.image_outlined
                            : kind == 'LOCATION'
                            ? Icons.place_outlined
                            : Icons.chat_bubble_outline_rounded;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () async {
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ChatPage(conversation: conversation),
                                ),
                              );
                              if (mounted) refresh();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      _conversationAvatar(
                                        conversation['otherUserProfileImageUrl']
                                            ?.toString(),
                                        conversation['otherUserName']
                                            ?.toString(),
                                        radius: 25,
                                      ),
                                      if (unread > 0)
                                        Positioned(
                                          right: -1,
                                          bottom: 0,
                                          child: Container(
                                            width: 13,
                                            height: 13,
                                            decoration: BoxDecoration(
                                              color: _appPrimary,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: _appSurface,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                conversation['otherUserName']
                                                        ?.toString() ??
                                                    'Conversation',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: unread > 0
                                                      ? FontWeight.w900
                                                      : FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              _inboxTimestamp(
                                                conversation['lastMessageAt'] ??
                                                    conversation['createdAt'],
                                              ),
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: unread > 0
                                                    ? _appPrimary
                                                    : _appMuted,
                                                fontWeight: unread > 0
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.volunteer_activism_outlined,
                                              size: 13,
                                              color: _appPrimary,
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: Text(
                                                conversation['donationTitle']
                                                        ?.toString() ??
                                                    'Community chat',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: _appMuted,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 7),
                                        Row(
                                          children: [
                                            Icon(
                                              previewIcon,
                                              size: 15,
                                              color:
                                                  conversation['lastMessageDeleted'] ==
                                                      true
                                                  ? _appMuted
                                                  : unread > 0
                                                  ? _appPrimary
                                                  : _appMuted,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                preview,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: unread > 0
                                                      ? _appText
                                                      : _appMuted,
                                                  fontStyle:
                                                      conversation['lastMessageDeleted'] ==
                                                          true
                                                      ? FontStyle.italic
                                                      : FontStyle.normal,
                                                  fontWeight: unread > 0
                                                      ? FontWeight.w700
                                                      : FontWeight.w400,
                                                ),
                                              ),
                                            ),
                                            if (unread > 0)
                                              Container(
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 22,
                                                    ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: _appPrimary,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Text(
                                                  unread > 99
                                                      ? '99+'
                                                      : '$unread',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: _appOnPrimary,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _appMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      );
    },
  );

  Widget _inboxFilter(String label, bool unread, int count) {
    final selected = unreadOnly == unread;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
          ),
        ],
      ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => unreadOnly = unread),
      selectedColor: _appPrimary,
      backgroundColor: _appSurface,
      side: BorderSide(color: selected ? _appPrimary : _appOutline),
      labelStyle: TextStyle(
        color: selected ? _appOnPrimary : _appMuted,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  String _inboxTimestamp(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '');
    if (value == null) return '';
    final now = DateTime.now();
    final local = value.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    if (day == today) {
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour >= 12 ? 'PM' : 'AM'}';
    }
    if (today.difference(day).inDays == 1) return 'Yesterday';
    return '${local.day}/${local.month}/${local.year}';
  }
}

class DonorProfilePage extends StatefulWidget {
  const DonorProfilePage({super.key, required this.donorId});
  final int donorId;
  @override
  State<DonorProfilePage> createState() => _DonorProfilePageState();
}

class _DonorProfilePageState extends State<DonorProfilePage> {
  @override
  Widget build(BuildContext context) =>
      PublicProfilePage(userId: widget.donorId);
}

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({super.key, required this.userId});
  final int userId;
  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = Api.instance.dio
        .get('/profiles/${widget.userId}')
        .then((r) => r.data);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Community profile')),
    body: FutureBuilder<dynamic>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return ErrorPane(
            onRetry: () => setState(
              () => future = Api.instance.dio
                  .get('/profiles/${widget.userId}')
                  .then((r) => r.data),
            ),
          );
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final profile = Map<String, dynamic>.from(snapshot.data);
        final name = profile['name']?.toString() ?? 'Member';
        final imagePath = profile['profileImageUrl']?.toString();
        final imageUrl = imagePath == null || imagePath.isEmpty
            ? null
            : Uri.parse(Api.instance.dio.options.baseUrl)
                  .resolve(imagePath)
                  .toString();
        final isDonor = profile['role'] == 'DONOR';
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 48,
                backgroundImage: imageUrl == null
                    ? null
                    : NetworkImage(imageUrl),
                child: imageUrl == null
                    ? Text(name.characters.first.toUpperCase())
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              '${isDonor ? 'Donor' : 'Recipient'} · ${profile['city']?.toString().isNotEmpty == true ? profile['city'] : 'City not provided'}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Card(
              child: ListTile(
                leading: Icon(Icons.star_rounded, color: _appWarning),
                title: Text(
                  '${(profile['averageRating'] as num? ?? 0).toStringAsFixed(1)} / 5',
                ),
                subtitle: Text('${profile['reviewsReceived'] ?? 0} reviews'),
              ),
            ),
            Card(
              child: ListTile(
                leading: Icon(
                  isDonor ? Icons.volunteer_activism_outlined : Icons.done_all,
                ),
                title: Text(isDonor ? 'Listings shared' : 'Requests completed'),
                trailing: Text(
                  '${isDonor ? profile['listingsPosted'] ?? 0 : profile['pickupsCompleted'] ?? 0}',
                ),
              ),
            ),
            if (profile['joinedAt'] != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: const Text('Member since'),
                  trailing: Text(
                    profile['joinedAt'].toString().split('T').first,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ProfileReviews(userId: widget.userId),
            OutlinedButton.icon(
              onPressed: () => _reportPerson(context, widget.userId, name),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Report this person'),
            ),
          ],
        );
      },
    ),
  );
}

class ProfileReviews extends StatefulWidget {
  const ProfileReviews({super.key, required this.userId});
  final int userId;
  @override
  State<ProfileReviews> createState() => _ProfileReviewsState();
}

class _ProfileReviewsState extends State<ProfileReviews> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = Api.instance.dio
        .get('/profiles/${widget.userId}/ratings')
        .then((r) => r.data);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const SizedBox.shrink();
      if (!snapshot.hasData)
        return const Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: CircularProgressIndicator()),
        );
      final reviews = (snapshot.data as List)
          .map((r) => Map<String, dynamic>.from(r))
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reviews',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (reviews.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.rate_review_outlined),
                title: Text('No reviews yet'),
                subtitle: Text(
                  'Reviews from completed pickups will appear here.',
                ),
              ),
            ),
          ...reviews.map(
            (r) => Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r['reviewerName']?.toString() ?? 'Community member',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Icon(Icons.star_rounded, size: 18, color: _appWarning),
                        Text(
                          '${r['score'] ?? 0}/5',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r['donationTitle']?.toString() ?? 'Completed pickup',
                      style: TextStyle(color: _appMuted, fontSize: 12),
                    ),
                    if ((r['review']?.toString().trim().isNotEmpty ??
                        false)) ...[
                      const SizedBox(height: 8),
                      Text(r['review'].toString()),
                    ],
                    const SizedBox(height: 5),
                    Text(
                      r['createdAt']?.toString().split('T').first ?? '',
                      style: TextStyle(color: _appMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = Api.instance.dio.get('/favorites').then((r) => r.data);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (c, s) => s.hasError
        ? ErrorPane(
            onRetry: () => setState(
              () => future = Api.instance.dio
                  .get('/favorites')
                  .then((r) => r.data),
            ),
          )
        : !s.hasData
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            children: (s.data as List)
                .map((x) => DonationCard(item: Map<String, dynamic>.from(x)))
                .toList(),
          ),
  );
}

class RecsPage extends StatefulWidget {
  const RecsPage({super.key});
  @override
  State<RecsPage> createState() => _RecsPageState();
}

class _RecsPageState extends State<RecsPage> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = Api.instance.dio.get('/recommendations').then((r) => r.data);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (c, s) => s.hasError
        ? ErrorPane(
            onRetry: () => setState(
              () => future = Api.instance.dio
                  .get('/recommendations')
                  .then((r) => r.data),
            ),
          )
        : !s.hasData
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            children: (s.data as List)
                .map((x) => DonationCard(item: Map<String, dynamic>.from(x)))
                .toList(),
          ),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Map<String, dynamic> user;
  bool uploading = false;
  @override
  void initState() {
    super.initState();
    user = Map<String, dynamic>.from(widget.user);
  }

  String? get imageUrl {
    final path = user['profileImageUrl']?.toString();
    if (path == null || path.isEmpty) return null;
    return Uri.parse(Api.instance.dio.options.baseUrl).resolve(path).toString();
  }

  Future<void> changePhoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1200,
    );
    if (image == null || !mounted) return;
    setState(() => uploading = true);
    try {
      final response = await Api.instance.dio.post(
        '/profile/photo',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(
            image.path,
            filename: image.name,
          ),
        }),
      );
      if (mounted) {
        setState(() => user = Map<String, dynamic>.from(response.data));
        snack(context, 'Profile photo updated.');
      }
    } on DioException catch (e) {
      if (mounted)
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not upload your photo.',
        );
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Center(
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            CircleAvatar(
              radius: 52,
              backgroundImage: imageUrl == null
                  ? null
                  : NetworkImage(imageUrl!),
              onBackgroundImageError: imageUrl == null ? null : (_, _) {},
              child: imageUrl == null
                  ? Text(
                      (user['name'] ?? '?')[0].toString().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            CircleAvatar(
              radius: 18,
              child: IconButton(
                padding: EdgeInsets.zero,
                tooltip: 'Change profile photo',
                onPressed: uploading ? null : changePhoto,
                icon: uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt_outlined, size: 18),
              ),
            ),
          ],
        ),
      ),
      Text(
        user['name'] ?? '',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      Text(
        user['username'] ?? user['email'] ?? '',
        textAlign: TextAlign.center,
      ),
      Text(
        '${user['role']} · ${user['city'] ?? 'City not set'}',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      ProfileReviews(userId: (user['id'] as num?)?.toInt() ?? 0),
    ],
  );
}

class ThemeOptionsPage extends StatelessWidget {
  const ThemeOptionsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('App appearance')),
    body: AnimatedBuilder(
      animation: ShareKindThemeController.instance,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Choose your colors',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Your choice is saved on this device and works for every account role.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          for (final option in ShareKindTheme.options)
            _ThemeOptionTile(
              theme: option,
              selected:
                  ShareKindThemeController.instance.selected.id == option.id,
              onTap: () => ShareKindThemeController.instance.choose(option),
            ),
        ],
      ),
    ),
  );
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    currentPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (currentPassword.text.isEmpty) {
      setState(() => error = 'Enter your current password.');
      return;
    }
    if (newPassword.text.length < 10 || newPassword.text.length > 72) {
      setState(
        () => error = 'Choose a new password between 10 and 72 characters.',
      );
      return;
    }
    if (newPassword.text != confirmPassword.text) {
      setState(() => error = 'The new passwords do not match.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.instance.dio.put(
        '/auth/password',
        data: {
          'currentPassword': currentPassword.text,
          'newPassword': newPassword.text,
        },
      );
      if (!mounted) return;
      snack(context, 'Your password has been updated.');
      Navigator.pop(context);
    } on DioException catch (exception) {
      if (!mounted) return;
      setState(
        () => error = exception.response?.data is Map
            ? exception.response?.data['message']?.toString() ??
                  'Could not update your password.'
            : 'Cannot reach the server.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change password')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Keep your account secure',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Enter your current password, then choose a new one with at least 10 characters.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: currentPassword,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Current password',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: newPassword,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New password',
            prefixIcon: Icon(Icons.key_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: confirmPassword,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Confirm new password',
            prefixIcon: Icon(Icons.verified_user_outlined),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: busy ? null : save,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_rounded),
          label: Text(busy ? 'Updating…' : 'Update password'),
        ),
      ],
    ),
  );
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final ShareKindTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 11),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: selected ? theme.primary : Theme.of(context).dividerColor,
        width: selected ? 2 : 1,
      ),
    ),
    child: ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      leading: Container(
        width: 52,
        height: 42,
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.primary.withValues(alpha: .45)),
        ),
        child: Center(
          child: Container(
            width: 31,
            height: 19,
            decoration: BoxDecoration(
              color: theme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      title: Text(
        theme.name,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(theme.description),
      trailing: selected
          ? Icon(Icons.check_circle, color: theme.primary)
          : Icon(Icons.circle_outlined, color: Theme.of(context).hintColor),
    ),
  );
}

class SecurityQuestionsSetupPage extends StatefulWidget {
  const SecurityQuestionsSetupPage({super.key});
  @override
  State<SecurityQuestionsSetupPage> createState() =>
      _SecurityQuestionsSetupPageState();
}

class _SecurityQuestionsSetupPageState
    extends State<SecurityQuestionsSetupPage> {
  final currentPassword = TextEditingController();
  final answers = List.generate(4, (_) => TextEditingController());
  bool busy = false;
  String? error;

  @override
  void dispose() {
    currentPassword.dispose();
    for (final answer in answers) {
      answer.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (currentPassword.text.isEmpty ||
        answers.any((answer) => answer.text.trim().isEmpty)) {
      setState(
        () => error = 'Enter your current password and all four answers.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.instance.dio.put(
        '/auth/security-questions',
        data: {
          'currentPassword': currentPassword.text,
          'answer1': answers[0].text.trim(),
          'answer2': answers[1].text.trim(),
          'answer3': answers[2].text.trim(),
          'answer4': answers[3].text.trim(),
        },
      );
      if (mounted) {
        snack(context, 'Password recovery answers saved.');
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ??
                    'Could not save answers.'
              : 'Cannot reach the server.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Password recovery')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Choose answers you can remember. Your answers are stored as protected hashes. You will need all four to reset your password.',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: currentPassword,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Current password'),
        ),
        for (var i = 0; i < recoveryQuestions.length; i++)
          TextField(
            controller: answers[i],
            decoration: InputDecoration(labelText: recoveryQuestions[i]),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Saving…' : 'Save recovery answers'),
        ),
      ],
    ),
  );
}

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key});
  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final username = TextEditingController();
  final answers = List.generate(4, (_) => TextEditingController());
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();
  bool busy = false;
  int step = 0;
  bool completed = false;
  String? resetToken;
  String? error;

  @override
  void dispose() {
    username.dispose();
    for (final answer in answers) {
      answer.dispose();
    }
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> startRecovery() async {
    if (username.text.trim().isEmpty) {
      setState(() => error = 'Enter your username.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.instance.dio.post(
        '/auth/password/reset/start',
        data: {'username': username.text.trim()},
      );
      if (mounted) {
        setState(() {
          step = 1;
          error = null;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ?? 'Account could not be verified. Check the username or contact an administrator.'
              : 'Cannot reach the server.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verifyAnswers() async {
    if (answers.any((answer) => answer.text.trim().isEmpty)) {
      setState(() => error = 'Please answer all four recovery questions.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await Api.instance.dio.post(
        '/auth/password/reset/verify',
        data: {
          'username': username.text.trim(),
          'answer1': answers[0].text.trim(),
          'answer2': answers[1].text.trim(),
          'answer3': answers[2].text.trim(),
          'answer4': answers[3].text.trim(),
        },
      );
      if (!mounted) return;
      setState(() {
        resetToken = response.data['resetToken']?.toString();
        step = 2;
      });
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ??
                    'Username or recovery answers are incorrect.'
              : 'Cannot reach the server.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (newPassword.text.length < 10 || newPassword.text.length > 72) {
      setState(() => error = 'Choose a password between 10 and 72 characters.');
      return;
    }
    if (newPassword.text != confirmPassword.text) {
      setState(() => error = 'The new passwords do not match.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.instance.dio.post(
        '/auth/password/reset/complete',
        data: {'resetToken': resetToken, 'newPassword': newPassword.text},
      );
      if (mounted) setState(() => completed = true);
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ??
                    'Could not reset password.'
              : 'Cannot reach the server.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Reset password'),
      leading: step > 0 && !completed
          ? IconButton(
              tooltip: 'Back',
              onPressed: busy
                  ? null
                  : () => setState(() {
                      step--;
                      error = null;
                      if (step < 2) resetToken = null;
                    }),
              icon: const Icon(Icons.arrow_back_rounded),
            )
          : null,
    ),
    body: completed
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_outline, size: 54),
                  const SizedBox(height: 12),
                  const Text('Password updated. You can sign in now.'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to sign in'),
                  ),
                ],
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'STEP ${step + 1} OF 3',
                style: TextStyle(
                  color: _appPrimary,
                  fontSize: 11,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (step + 1) / 3,
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                switch (step) {
                  0 => 'Find your account',
                  1 => 'Verify your answers',
                  _ => 'Choose a new password',
                },
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(switch (step) {
                0 => 'Enter the username you use to sign in.',
                1 => 'Answer the four questions you set when creating your account.',
                _ => 'Your answers were verified. Set and confirm your new password.',
              }, style: TextStyle(color: _appMuted)),
              const SizedBox(height: 18),
              if (step == 0)
                TextField(
                  controller: username,
                  autofocus: true,
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                ),
              if (step == 1)
                for (var i = 0; i < recoveryQuestions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: answers[i],
                      decoration: InputDecoration(
                        labelText: recoveryQuestions[i],
                        prefixIcon: const Icon(Icons.shield_outlined),
                      ),
                    ),
                  ),
              if (step == 2) ...[
                TextField(
                  controller: newPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New password (10–72 characters)',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm new password',
                    prefixIcon: Icon(Icons.lock_reset_rounded),
                  ),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy
                    ? null
                    : switch (step) {
                        0 => startRecovery,
                        1 => verifyAnswers,
                        _ => reset,
                      },
                child: Text(
                  busy
                      ? (step == 1 ? 'Checking answers…' : 'Updating…')
                      : switch (step) {
                          0 => 'Continue',
                          1 => 'Verify answers',
                          _ => 'Update password',
                        },
                ),
              ),
            ],
          ),
  );
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, this.onNavigate});
  final void Function(int destination, String? roleFilter)? onNavigate;
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  late Future<dynamic> future;
  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/admin/stats')).data;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (c, s) {
      if (s.hasError) {
        return ErrorPane(onRetry: () => setState(() => future = load()));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final stats = Map<String, dynamic>.from(s.data as Map);
      final metrics = <(String, String, IconData, int, String?)>[
        ('totalUsers', 'Community members', Icons.groups_2_outlined, 1, null),
        ('donors', 'Donors', Icons.volunteer_activism_outlined, 1, 'DONOR'),
        ('recipients', 'Recipients', Icons.people_alt_outlined, 1, 'RECIPIENT'),
        (
          'activeUsers',
          'Active accounts',
          Icons.verified_user_outlined,
          1,
          null,
        ),
        ('totalDonations', 'All listings', Icons.inventory_2_outlined, 2, null),
        (
          'availableDonations',
          'Available now',
          Icons.storefront_outlined,
          2,
          null,
        ),
        (
          'completedDonations',
          'Completed pickups',
          Icons.task_alt_outlined,
          2,
          null,
        ),
        ('openReports', 'Open reports', Icons.flag_outlined, 3, null),
      ];
      final categories =
          (stats['donationsByCategory'] as List? ?? const [])
              .map((raw) => Map<String, dynamic>.from(raw as Map))
              .toList()
            ..sort((a, b) => (b['count'] as num).compareTo(a['count'] as num));
      final largest = categories.fold<int>(1, (current, category) {
        final count = (category['count'] as num?)?.toInt() ?? 0;
        return count > current ? count : current;
      });
      return RefreshIndicator(
        onRefresh: () async => setState(() => future = load()),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_appPrimaryContainer, _appSurface],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADMIN CONSOLE',
                          style: TextStyle(
                            color: _appPrimary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Community overview',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: _appText,
                              ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Monitor activity and keep listings moving.',
                          style: TextStyle(color: _appMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Refresh dashboard',
                    onPressed: () => setState(() => future = load()),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _AdminSectionHeading(
              title: 'At a glance',
              subtitle: 'Live totals from the platform',
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) => GridView.count(
                crossAxisCount: constraints.maxWidth > 700 ? 3 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: constraints.maxWidth > 700 ? 1.8 : 1.42,
                children: metrics
                    .map(
                      (metric) => _AdminMetricCard(
                        value: stats[metric.$1] ?? 0,
                        label: metric.$2,
                        icon: metric.$3,
                        onTap: () =>
                            widget.onNavigate?.call(metric.$4, metric.$5),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),
            const _AdminSectionHeading(
              title: 'Listings by category',
              subtitle: 'Where community donations are coming from',
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: categories.isEmpty
                    ? const Text(
                        'Category activity will appear here as listings are added.',
                      )
                    : Column(
                        children: categories.map((category) {
                          final count =
                              (category['count'] as num?)?.toInt() ?? 0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        pretty(
                                          category['category']?.toString() ??
                                              'Other',
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$count',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: LinearProgressIndicator(
                                    value: count / largest,
                                    minHeight: 7,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _AdminSectionHeading extends StatelessWidget {
  const _AdminSectionHeading({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 3),
      Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ],
  );
}

class _AdminMetricCard extends StatelessWidget {
  const _AdminMetricCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final dynamic value;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class UsersPage extends StatefulWidget {
  const UsersPage({super.key, this.roleFilter});
  final String? roleFilter;
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late Future<dynamic> future;
  late Future<dynamic> auditFuture;
  final search = TextEditingController();
  String statusFilter = 'ALL';
  String roleFilter = 'ALL';
  @override
  void initState() {
    super.initState();
    roleFilter = widget.roleFilter ?? 'ALL';
    future = load();
    auditFuture = loadRoleChanges();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<dynamic> load() async => (await Api.instance.dio.get(
    '/admin/users',
    queryParameters: {
      if (search.text.trim().isNotEmpty) 'q': search.text.trim(),
      if (roleFilter != 'ALL') 'role': roleFilter,
      'size': 100,
    },
  )).data;

  Future<dynamic> loadRoleChanges() async =>
      (await Api.instance.dio.get('/admin/role-changes')).data;

  Future<void> changeStatus(Map<String, dynamic> user, String status) async {
    final userStatus = user['status']?.toString() ?? 'ACTIVE';
    final actionDescription = switch (status) {
      'SUSPENDED' => 'This temporarily blocks sign-in and hides their active listings. Pending requests will be cancelled. You can restore access later.',
      'BANNED' => 'This permanently blocks sign-in and hides their listings. Open requests will be cancelled, and this action cannot be reversed. Account and history records will be kept for admin review.',
      _ => userStatus == 'BANNED' ? 'Banned accounts cannot be reactivated.' : 'This restores access and makes the user’s active listings visible again. Requests cancelled during suspension will stay cancelled.',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(switch (status) {
          'SUSPENDED' => 'Suspend account temporarily?',
          'BANNED' => 'Permanently ban account?',
          _ => 'Restore account access?',
        }),
        content: Text('${user['name']}: $actionDescription'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(switch (status) {
              'SUSPENDED' => 'Suspend temporarily',
              'BANNED' => 'Ban permanently',
              _ => 'Restore access',
            }),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Api.instance.dio.patch(
        '/admin/users/${user['id']}/status',
        data: {'status': status},
      );
      if (mounted) {
        snack(context, switch (status) {
          'SUSPENDED' => 'Account suspended. Active listings are hidden.',
          'BANNED' => 'Account permanently banned. Listings are hidden.',
          _ => 'Account restored. Active listings are visible again.',
        });
        setState(() => future = load());
      }
    } on DioException catch (error) {
      if (mounted) {
        snack(
          context,
          error.response?.data is Map
              ? error.response?.data['message']?.toString() ??
                    'Could not update account.'
              : 'Could not update account.',
        );
      }
    }
  }

  Future<void> changeRole(Map<String, dynamic> user, String role) async {
    final promoting = role == 'ADMIN';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(promoting ? 'Make app admin?' : 'Remove app admin access?'),
        content: Text(
          promoting
              ? '${user['name']} will be able to manage accounts, listings, requests, and reports across the entire app. Only promote someone you trust.'
              : '${user['name']} will lose app-wide admin access and become a ${pretty(role).toLowerCase()}. This change will be recorded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(promoting ? 'Make app admin' : 'Remove access'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Api.instance.dio.patch(
        '/admin/users/${user['id']}/role',
        data: {'role': role},
      );
      if (mounted) {
        snack(
          context,
          promoting ? 'App administrator added.' : 'Admin role updated.',
        );
        setState(() {
          future = load();
          auditFuture = loadRoleChanges();
        });
      }
    } on DioException catch (error) {
      if (mounted) {
        snack(
          context,
          error.response?.data is Map
              ? error.response?.data['message']?.toString() ??
                    'Could not update account role.'
              : 'Could not update account role.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (c, s) {
      if (s.hasError) {
        return ErrorPane(onRetry: () => setState(() => future = load()));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final payload = Map<String, dynamic>.from(s.data as Map);
      final allUsers = (payload['items'] as List? ?? const [])
          .map((u) => Map<String, dynamic>.from(u as Map))
          .toList();
      final users = statusFilter == 'ALL'
          ? allUsers
          : allUsers.where((u) => u['status'] == statusFilter).toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        children: [
          _AdminSectionHeading(
            title: roleFilter == 'ALL'
                ? 'People'
                : '${pretty(roleFilter)} accounts',
            subtitle:
                '${payload['totalItems'] ?? allUsers.length} accounts in the community',
          ),
          const SizedBox(height: 14),
          FutureBuilder<dynamic>(
            future: auditFuture,
            builder: (context, auditSnapshot) {
              if (!auditSnapshot.hasData || auditSnapshot.hasError) {
                return const SizedBox.shrink();
              }
              final changes = (auditSnapshot.data as List)
                  .map((row) => Map<String, dynamic>.from(row as Map))
                  .toList();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent admin role changes',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 5),
                      if (changes.isEmpty)
                        Text(
                          'Role changes will be recorded here.',
                          style: TextStyle(color: _appMuted),
                        )
                      else
                        ...changes.take(5).map((change) {
                          final promoted = change['newRole'] == 'ADMIN';
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              promoted
                                  ? Icons.admin_panel_settings_outlined
                                  : Icons.manage_accounts_outlined,
                              color: _appPrimary,
                            ),
                            title: Text(
                              '${change['actorName'] ?? 'Admin'} ${promoted ? 'made' : 'changed'} ${change['targetName'] ?? 'a user'} ${promoted ? 'an app admin' : 'to ${pretty(change['newRole']?.toString() ?? 'USER')}'}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            subtitle: Text(
                              '${pretty(change['previousRole']?.toString() ?? 'USER')} → ${pretty(change['newRole']?.toString() ?? 'USER')} · ${change['createdAt']?.toString().split('T').first ?? ''}',
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => setState(() => future = load()),
            decoration: InputDecoration(
              hintText: 'Search name or email',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search users',
                onPressed: () => setState(() => future = load()),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ALL', 'DONOR', 'RECIPIENT', 'ADMIN']
                  .map(
                    (value) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          value == 'ALL' ? 'All roles' : pretty(value),
                        ),
                        selected: roleFilter == value,
                        onSelected: (_) => setState(() {
                          roleFilter = value;
                          future = load();
                        }),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ALL', 'ACTIVE', 'SUSPENDED', 'BANNED']
                  .map(
                    (value) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(value == 'ALL' ? 'All' : pretty(value)),
                        selected: statusFilter == value,
                        onSelected: (_) => setState(() => statusFilter = value),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (users.isEmpty)
            const EmptyPane(
              title: 'No matching accounts',
              subtitle: 'Try another search or status filter.',
            ),
          ...users.map(
            (user) => Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: _appPrimaryContainer,
                      child: Text(
                        (user['name']?.toString().isNotEmpty ?? false)
                            ? user['name'].toString()[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: _appPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user['name']?.toString() ?? 'Unnamed user',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            user['username']?.toString() ??
                                user['email']?.toString() ??
                                '',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children: [
                              _AdminTag(
                                label: pretty(
                                  user['role']?.toString() ?? 'USER',
                                ),
                                icon: Icons.person_outline,
                              ),
                              _AdminTag(
                                label: pretty(
                                  user['status']?.toString() ?? 'ACTIVE',
                                ),
                                icon: Icons.circle,
                                tone: user['status'] == 'ACTIVE'
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.secondary,
                              ),
                              if ((user['city']?.toString().isNotEmpty ??
                                  false))
                                _AdminTag(
                                  label: user['city'].toString(),
                                  icon: Icons.location_on_outlined,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if ((user['id'] as num?)?.toInt() == Api.instance.userId)
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.admin_panel_settings_outlined,
                          color: _appPrimary,
                        ),
                      )
                    else if (user['status'] == 'BANNED' &&
                        user['role'] != 'ADMIN')
                      Padding(
                        padding: EdgeInsets.all(8),
                        child: Tooltip(
                          message: 'Permanently banned',
                          child: Icon(Icons.gavel_rounded, color: _appError),
                        ),
                      )
                    else
                      PopupMenuButton<String>(
                        tooltip: 'Account actions',
                        onSelected: (value) {
                          if (value.startsWith('ROLE:')) {
                            changeRole(user, value.substring(5));
                          } else {
                            changeStatus(user, value);
                          }
                        },
                        itemBuilder: (_) => [
                          if (user['role'] != 'ADMIN')
                            const PopupMenuItem(
                              value: 'ROLE:ADMIN',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.admin_panel_settings_outlined,
                                ),
                                title: Text('Make app admin'),
                              ),
                            ),
                          if (user['role'] == 'ADMIN') ...[
                            const PopupMenuItem(
                              value: 'ROLE:DONOR',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.volunteer_activism_outlined,
                                ),
                                title: Text('Remove admin → Donor'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'ROLE:RECIPIENT',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.person_outline),
                                title: Text('Remove admin → Recipient'),
                              ),
                            ),
                          ],
                          if (user['role'] != 'ADMIN') ...[
                            const PopupMenuDivider(),
                            if (user['status'] == 'SUSPENDED')
                              const PopupMenuItem(
                                value: 'ACTIVE',
                                child: Text('Restore access'),
                              ),
                            if (user['status'] == 'ACTIVE')
                              const PopupMenuItem(
                                value: 'SUSPENDED',
                                child: Text('Suspend temporarily'),
                              ),
                            const PopupMenuItem(
                              value: 'BANNED',
                              child: Text('Ban permanently'),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class AdminDonationsPage extends StatefulWidget {
  const AdminDonationsPage({super.key});
  @override
  State<AdminDonationsPage> createState() => _AdminDonationsPageState();
}

class _AdminDonationsPageState extends State<AdminDonationsPage> {
  late Future<dynamic> future;
  final search = TextEditingController();
  String statusFilter = 'ALL';
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/admin/donations')).data;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> removeListing(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this listing?'),
        content: Text(
          '“${item['title'] ?? 'Donation'}” will be removed from the community.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove listing'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Api.instance.dio.delete('/admin/donations/${item['id']}');
      if (mounted) {
        snack(context, 'Listing removed.');
        setState(() => future = load());
      }
    } on DioException catch (error) {
      if (mounted) {
        snack(
          context,
          error.response?.data is Map
              ? error.response?.data['message']?.toString() ??
                    'Could not remove listing.'
              : 'Could not remove listing.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ErrorPane(onRetry: () => setState(() => future = load()));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final allItems = (snapshot.data as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      final items = allItems.where((item) {
        final matchesStatus =
            statusFilter == 'ALL' || item['status'] == statusFilter;
        final query = search.text.trim().toLowerCase();
        final matchesQuery =
            query.isEmpty ||
            [
              item['title'],
              item['donorName'],
              item['city'],
              item['pickupAddress'],
            ].any(
              (value) =>
                  value?.toString().toLowerCase().contains(query) ?? false,
            );
        return matchesStatus && matchesQuery;
      }).toList();
      if (items.isEmpty) {
        if (allItems.isEmpty) {
          return const EmptyPane(
            title: 'No listings yet',
            subtitle: 'Community listings will appear here.',
          );
        }
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        children: [
          _AdminSectionHeading(
            title: 'Listings',
            subtitle: '${allItems.length} total community posts',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search title, donor, or city',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Search listings',
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  ['ALL', 'AVAILABLE', 'RESERVED', 'PICKED_UP', 'CANCELLED']
                      .map(
                        (value) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(value == 'ALL' ? 'All' : pretty(value)),
                            selected: statusFilter == value,
                            onSelected: (_) =>
                                setState(() => statusFilter = value),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const EmptyPane(
              title: 'No matching listings',
              subtitle: 'Try a different search or status filter.',
            ),
          ...items.map(
            (item) => Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _appPrimaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['title']?.toString() ?? 'Donation',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${item['donorName'] ?? 'Unknown donor'} · ${item['city'] ?? 'No city'}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AdminTag(
                          label: pretty(
                            item['status']?.toString() ?? 'AVAILABLE',
                          ),
                          icon: Icons.circle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${pretty(item['category']?.toString() ?? 'OTHER')} · ${item['availableQuantity'] ?? item['quantity'] ?? 0} available',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if ((item['pickupAddress']?.toString().isNotEmpty ?? false))
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          item['pickupAddress'].toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                    const SizedBox(height: 9),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => removeListing(item),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Remove listing'),
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class AdminRequestsPage extends StatefulWidget {
  const AdminRequestsPage({super.key});
  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  late Future<dynamic> future;
  final search = TextEditingController();
  String statusFilter = 'ALL';
  final Set<dynamic> busy = {};
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/admin/requests')).data;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> act(Map<String, dynamic> row, String action) async {
    final id = row['id'];
    setState(() => busy.add(id));
    try {
      if (action == 'complete') {
        await Api.instance.dio.patch('/admin/requests/$id/complete');
      } else {
        await Api.instance.dio.patch(
          '/admin/requests/$id/decision',
          data: {'status': action},
        );
      }
      if (mounted) {
        snack(context, 'Request updated.');
        setState(() => future = load());
      }
    } on DioException catch (e) {
      if (mounted)
        snack(
          context,
          e.response?.data is Map
              ? e.response?.data['message']?.toString() ??
                    'Could not update request.'
              : 'Could not update request.',
        );
    } finally {
      if (mounted) setState(() => busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError)
        return ErrorPane(onRetry: () => setState(() => future = load()));
      if (!snapshot.hasData)
        return const Center(child: CircularProgressIndicator());
      final all = (snapshot.data as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      final q = search.text.trim().toLowerCase();
      final rows = all
          .where(
            (r) =>
                (statusFilter == 'ALL' || r['status'] == statusFilter) &&
                [
                  r['donationTitle'],
                  r['donorName'],
                  r['recipientName'],
                ].any((v) => v?.toString().toLowerCase().contains(q) ?? false),
          )
          .toList();
      return RefreshIndicator(
        onRefresh: () async => setState(() => future = load()),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
          children: [
            _AdminSectionHeading(
              title: 'Donation requests',
              subtitle: '${all.length} requests across the community',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search listing, donor, or recipient',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    [
                          'ALL',
                          'PENDING',
                          'ACCEPTED',
                          'COMPLETED',
                          'CANCELLED',
                          'REJECTED',
                        ]
                        .map(
                          (v) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(v == 'ALL' ? 'All' : pretty(v)),
                              selected: statusFilter == v,
                              onSelected: (_) =>
                                  setState(() => statusFilter = v),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            if (all.isEmpty)
              const EmptyPane(
                title: 'No requests yet',
                subtitle: 'Donation requests will appear here.',
              ),
            if (all.isNotEmpty && rows.isEmpty)
              const EmptyPane(
                title: 'No matching requests',
                subtitle: 'Try another search or status.',
              ),
            ...rows.map(
              (r) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r['donationTitle']?.toString() ?? 'Donation',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          _AdminTag(
                            label: pretty(r['status']?.toString() ?? 'PENDING'),
                            icon: Icons.circle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Donor: ${r['donorName'] ?? 'Unknown'}  ·  Recipient: ${r['recipientName'] ?? 'Unknown'}',
                      ),
                      Text('Quantity: ${r['quantity'] ?? 1}'),
                      if ((r['message']?.toString().isNotEmpty ?? false))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('“${r['message']}”'),
                        ),
                      if (r['status'] == 'PENDING' ||
                          r['status'] == 'ACCEPTED') ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (r['status'] == 'PENDING')
                              OutlinedButton.icon(
                                onPressed: busy.contains(r['id'])
                                    ? null
                                    : () => act(r, 'REJECTED'),
                                icon: const Icon(Icons.close),
                                label: const Text('Reject'),
                              ),
                            if (r['status'] == 'PENDING')
                              FilledButton.icon(
                                onPressed: busy.contains(r['id'])
                                    ? null
                                    : () => act(r, 'ACCEPTED'),
                                icon: const Icon(Icons.check),
                                label: const Text('Approve'),
                              ),
                            if (r['status'] == 'ACCEPTED')
                              FilledButton.icon(
                                onPressed: busy.contains(r['id'])
                                    ? null
                                    : () => act(r, 'complete'),
                                icon: const Icon(Icons.done_all),
                                label: const Text('Complete'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});
  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  late Future<dynamic> future;
  String statusFilter = 'OPEN';
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/admin/reports')).data;
  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ErrorPane(onRetry: () => setState(() => future = load()));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final reports = (snapshot.data as List)
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .toList();
      if (reports.isEmpty) {
        return const EmptyPane(
          title: 'No reports',
          subtitle: 'New community reports will appear here.',
        );
      }
      final visibleReports = statusFilter == 'ALL'
          ? reports
          : reports
                .where((report) => report['status'] == statusFilter)
                .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
        children: [
          _AdminSectionHeading(
            title: 'Community reports',
            subtitle: '${reports.length} reports · review and resolve concerns',
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['OPEN', 'REVIEWED', 'RESOLVED', 'DISMISSED', 'ALL']
                  .map(
                    (value) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(value == 'ALL' ? 'All' : pretty(value)),
                        selected: statusFilter == value,
                        onSelected: (_) => setState(() => statusFilter = value),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (visibleReports.isEmpty)
            const EmptyPane(
              title: 'No reports in this view',
              subtitle: 'Choose another status to see more reports.',
            ),
          ...visibleReports.map(
            (report) => Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pretty(report['reason']?.toString() ?? 'REPORT'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _AdminTag(
                          label: pretty(report['status']?.toString() ?? 'OPEN'),
                          icon: Icons.flag_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Reported by ${report['reporterName'] ?? 'Unknown user'}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report['reportedUserName'] != null
                          ? 'Account: ${report['reportedUserName']}'
                          : 'Listing: ${report['donationTitle'] ?? 'Unknown listing'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if ((report['details']?.toString().trim().isNotEmpty ??
                        false))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(report['details'].toString()),
                      ),
                    const SizedBox(height: 12),
                    if (report['reportedUserId'] != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _openReportedChat(report),
                          icon: const Icon(Icons.forum_outlined),
                          label: const Text('Open reported conversation'),
                        ),
                      ),
                      if (report['reportedUserRole'] != 'ADMIN' &&
                          report['reportedUserStatus'] != 'BANNED') ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _banReportedUser(report),
                            icon: const Icon(Icons.gavel_rounded),
                            label: const Text('Ban reported account'),
                            style: FilledButton.styleFrom(
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .error,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .error
                                  .withValues(alpha: .12),
                            ),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: report['status']?.toString() ?? 'OPEN',
                      decoration: const InputDecoration(
                        labelText: 'Update report status',
                        prefixIcon: Icon(Icons.tune_rounded),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'OPEN', child: Text('Open')),
                        DropdownMenuItem(
                          value: 'REVIEWED',
                          child: Text('Reviewed'),
                        ),
                        DropdownMenuItem(
                          value: 'RESOLVED',
                          child: Text('Resolved'),
                        ),
                        DropdownMenuItem(
                          value: 'DISMISSED',
                          child: Text('Dismissed'),
                        ),
                      ],
                      onChanged: (status) {
                        if (status != null && status != report['status']) {
                          _setReportStatus(report['id'], status);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _openReportedChat(Map<String, dynamic> report) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AdminReportedChatPage(report: report),
      ),
    );
  }

  Future<void> _banReportedUser(Map<String, dynamic> report) async {
    final userId = (report['reportedUserId'] as num?)?.toInt();
    if (userId == null || report['reportedUserRole'] == 'ADMIN') return;
    final name = report['reportedUserName']?.toString() ?? 'this account';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Permanently ban this person?'),
        content: Text(
          '$name will lose access. Their listings will be hidden and open requests cancelled. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ban permanently'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    try {
      await Api.instance.dio.patch(
        '/admin/users/$userId/status',
        data: {'status': 'BANNED'},
      );
      if (!mounted) return;
      snack(context, '$name was permanently banned.');
      setState(() => future = load());
    } on DioException catch (error) {
      if (!mounted) return;
      snack(
        context,
        error.response?.data?['message']?.toString() ??
            'Could not ban this person.',
      );
    }
  }

  Future<void> _setReportStatus(dynamic id, String status) async {
    try {
      await Api.instance.dio.patch(
        '/admin/reports/$id',
        queryParameters: {'status': status},
      );
      if (mounted) {
        snack(context, 'Report marked ${pretty(status).toLowerCase()}.');
        setState(() {
          // Keep the changed report visible in this section after it leaves
          // the currently selected status filter.
          statusFilter = 'ALL';
          future = load();
        });
      }
    } on DioException catch (error) {
      if (mounted) {
        snack(
          context,
          error.response?.data is Map
              ? error.response?.data['message']?.toString() ??
                    'Could not update report.'
              : 'Could not update report.',
        );
      }
    }
  }
}

class AdminReportedChatPage extends StatefulWidget {
  const AdminReportedChatPage({super.key, required this.report});
  final Map<String, dynamic> report;

  @override
  State<AdminReportedChatPage> createState() => _AdminReportedChatPageState();
}

class _AdminReportedChatPageState extends State<AdminReportedChatPage> {
  late Future<dynamic> future;

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  Future<dynamic> _load() async =>
      (await Api.instance.dio.get('/admin/reports/${widget.report['id']}/chat'))
          .data;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reported chat')),
    body: FutureBuilder<dynamic>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorPane(onRetry: () => setState(() => future = _load()));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final messages = (snapshot.data as List)
            .map((raw) => Map<String, dynamic>.from(raw as Map))
            .toList();
        if (messages.isEmpty) {
          return const EmptyPane(
            title: 'No conversation found',
            subtitle: 'There are no saved messages between the reporter and this person.',
          );
        }
        final reporter =
            widget.report['reporterName']?.toString() ?? 'Reporter';
        final reported =
            widget.report['reportedUserName']?.toString() ?? 'Reported person';
        final reporterId = (widget.report['reporterId'] as num?)?.toInt();
        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).dividerColor
                        .withValues(alpha: .55),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'REPORT REVIEW',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      _AdminTag(
                        label: pretty(
                          widget.report['status']?.toString() ?? 'OPEN',
                        ),
                        icon: Icons.flag_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ChatParticipant(
                          name: reporter,
                          label: 'Reporter',
                          icon: Icons.person_outline,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: _ChatParticipant(
                          name: reported,
                          label: 'Reported person',
                          icon: Icons.flag_outlined,
                        ),
                      ),
                    ],
                  ),
                  if ((widget.report['details']?.toString().trim().isNotEmpty ??
                      false)) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: .48),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        widget.report['details'].toString(),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Conversation',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    '${messages.length} messages',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 22),
                itemCount: messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) => _AdminTranscriptBubble(
                  message: messages[index],
                  isReporter:
                      (messages[index]['senderId'] as num?)?.toInt() ==
                      reporterId,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ChatParticipant extends StatelessWidget {
  const _ChatParticipant({
    required this.name,
    required this.label,
    required this.icon,
  });
  final String name;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 19,
        backgroundColor: Theme.of(context).colorScheme.primary
            .withValues(alpha: .14),
        child: Icon(
          icon,
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AdminTranscriptBubble extends StatelessWidget {
  const _AdminTranscriptBubble({
    required this.message,
    required this.isReporter,
  });
  final Map<String, dynamic> message;
  final bool isReporter;

  @override
  Widget build(BuildContext context) {
    final kind = message['kind']?.toString() ?? 'TEXT';
    final body = message['body']?.toString().trim() ?? '';
    final attachment = switch (kind) {
      'IMAGE' => (Icons.image_outlined, 'Image attachment'),
      'VOICE' => (Icons.mic_none_rounded, 'Voice message'),
      'LOCATION' => (Icons.location_on_outlined, 'Shared a location'),
      _ => (null, body),
    };
    final timestamp = DateTime.tryParse(message['createdAt']?.toString() ?? '')
        ?.toLocal();
    final time = timestamp == null
        ? ''
        : '${timestamp.hour % 12 == 0 ? 12 : timestamp.hour % 12}:${timestamp.minute.toString().padLeft(2, '0')} ${timestamp.hour >= 12 ? 'PM' : 'AM'}';
    final theme = Theme.of(context);
    final bubbleColor = isReporter
        ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: .72)
        : theme.colorScheme.primary.withValues(alpha: .14);
    return Align(
      alignment: isReporter ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .84,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isReporter ? 5 : 18),
              bottomRight: Radius.circular(isReporter ? 18 : 5),
            ),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: .4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message['senderName']?.toString() ??
                    (isReporter ? 'Reporter' : 'Reported person'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              if (attachment.$1 != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      attachment.$1,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      attachment.$2,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              else
                Text(
                  attachment.$2.isEmpty ? 'Message' : attachment.$2,
                  style: theme.textTheme.bodyMedium,
                ),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message['edited'] == true) ...[
                      Text(
                        'edited',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      time,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTag extends StatelessWidget {
  const _AdminTag({required this.label, required this.icon, this.tone});
  final String label;
  final IconData icon;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final color = tone ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<dynamic> load() async =>
      (await Api.instance.dio.get('/notifications')).data;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: FutureBuilder<dynamic>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorPane(onRetry: () => setState(() => future = load()));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data as List;
        if (rows.isEmpty) {
          return const EmptyPane(
            title: 'All caught up',
            subtitle: 'Your notifications will show here.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() => future = load()),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              _AdminSectionHeading(
                title: 'Your updates',
                subtitle:
                    '${rows.where((raw) => (raw as Map)['read'] != true).length} unread notifications',
              ),
              const SizedBox(height: 12),
              ...rows.map((raw) {
                final row = Map<String, dynamic>.from(raw);
                final unread = row['read'] != true;
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: unread
                          ? Theme.of(context).colorScheme.primary
                                .withValues(alpha: .15)
                          : null,
                      child: Icon(
                        unread
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_none,
                        color: unread
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                    ),
                    title: Text(
                      row['title']?.toString() ?? 'Update',
                      style: TextStyle(
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(row['body']?.toString() ?? ''),
                    ),
                    trailing: unread
                        ? IconButton(
                            tooltip: 'Mark as read',
                            icon: const Icon(Icons.done),
                            onPressed: () async {
                              try {
                                await Api.instance.dio.patch(
                                  '/notifications/${row['id']}/read',
                                );
                                if (mounted) setState(() => future = load());
                              } on DioException catch (e) {
                                if (mounted)
                                  snack(
                                    context,
                                    e.response?.data?['message']?.toString() ??
                                        'Could not update notification.',
                                  );
                              }
                            },
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: unread
                        ? () async {
                            try {
                              await Api.instance.dio.patch(
                                '/notifications/${row['id']}/read',
                              );
                              if (mounted) setState(() => future = load());
                            } on DioException catch (e) {
                              if (mounted)
                                snack(
                                  context,
                                  e.response?.data?['message']?.toString() ??
                                      'Could not update notification.',
                                );
                            }
                          }
                        : null,
                  ),
                );
              }),
            ],
          ),
        );
      },
    ),
  );
}

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({super.key});
  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final List<Map<String, String>> messages = [];
  bool busy = false;
  List<(String, IconData)> get suggestions => switch (Api.instance.role) {
    'DONOR' => const [
      ('Show my requests', Icons.inbox_outlined),
      ('How do I create a donation listing?', Icons.add_box_outlined),
      ('How do I arrange a safe pickup?', Icons.handshake_outlined),
      ('How do reviews work?', Icons.star_outline_rounded),
    ],
    'ADMIN' => const [
      ('How do I review user reports?', Icons.flag_outlined),
      ('How do I suspend or ban an account?', Icons.block_outlined),
      ('How do I manage listings?', Icons.inventory_2_outlined),
      (
        'How do I make another user an admin?',
        Icons.admin_panel_settings_outlined,
      ),
    ],
    _ => const [
      ('What items are available near me?', Icons.location_searching_rounded),
      ('Show my request status', Icons.inventory_2_outlined),
      ('How do I request an item?', Icons.volunteer_activism_outlined),
      ('How can I message a donor?', Icons.chat_bubble_outline_rounded),
    ],
  };
  String get welcomeQuestion => switch (Api.instance.role) {
    'DONOR' => 'What can I help you share?',
    'ADMIN' => 'What would you like to manage?',
    _ => 'What are you looking for?',
  };

  void startNewChat() {
    FocusScope.of(context).unfocus();
    setState(() {
      messages.clear();
      input.clear();
    });
  }

  Future<void> send([String? prompt]) async {
    final question = (prompt ?? input.text).trim();
    if (question.isEmpty || busy) return;
    input.clear();
    setState(() {
      messages.add({'text': question, 'who': 'user'});
      busy = true;
    });
    _scrollToBottom();
    try {
      final response = await Api.instance.dio.post(
        '/chatbot',
        data: {'message': question},
      );
      if (mounted) {
        setState(
          () => messages.add({
            'text': response.data['answer']?.toString() ?? 'Please try again.',
            'who': 'bot',
          }),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(
          () => messages.add({
            'text':
                e.response?.data?['message']?.toString() ??
                'The help service could not respond.',
            'who': 'bot',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _appPrimary.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.smart_toy_rounded, color: _appPrimary),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ShareKind assistant',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Text(
                'Live help for your account',
                style: TextStyle(fontSize: 11, color: _appMuted),
              ),
            ],
          ),
        ],
      ),
      actions: [
        if (messages.isNotEmpty)
          IconButton(
            tooltip: 'Start a new chat',
            onPressed: busy ? null : startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(21),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_appPrimaryContainer, _appSurface],
                        ),
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: _appOutline),
                        boxShadow: [
                          BoxShadow(
                            color: _appPrimary.withValues(alpha: .15),
                            blurRadius: 24,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: _appPrimary,
                                  borderRadius: BorderRadius.circular(17),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _appPrimary.withValues(alpha: .27),
                                      blurRadius: 18,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.smart_toy_rounded,
                                  size: 28,
                                  color: _appSurface,
                                ),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SHAREKIND HELPER',
                                      style: TextStyle(
                                        color: _appPrimary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                    SizedBox(height: 3),
                                    Text(
                                      'Here for your next step',
                                      style: TextStyle(
                                        color: _appText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.circle, size: 9, color: _appPrimary),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Text(
                            welcomeQuestion,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.4,
                                ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Get help with listings, requests, pickup, and using ShareKind.',
                            style: TextStyle(color: _appMuted, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 23),
                    Text(
                      'QUICK HELP',
                      style: TextStyle(
                        color: _appMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cardWidth = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: suggestions.map((suggestion) {
                            final prompt = suggestion.$1;
                            return SizedBox(
                              width: cardWidth,
                              child: Material(
                                color: _appSurface,
                                borderRadius: BorderRadius.circular(17),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(17),
                                  onTap: busy ? null : () => send(prompt),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 88,
                                    ),
                                    padding: const EdgeInsets.all(13),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(17),
                                      border: Border.all(color: _appOutline),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Icon(
                                          suggestion.$2,
                                          color: _appPrimary,
                                          size: 20,
                                        ),
                                        const SizedBox(height: 11),
                                        Text(
                                          prompt,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            height: 1.25,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                )
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
                  itemCount: messages.length + (busy ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (busy && index == messages.length) {
                      return Padding(
                        padding: EdgeInsets.only(top: 8, left: 3),
                        child: Row(
                          children: [
                            Icon(
                              Icons.smart_toy_rounded,
                              color: _appPrimary,
                              size: 19,
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 9),
                            Text(
                              'Thinking…',
                              style: TextStyle(color: _appMuted),
                            ),
                          ],
                        ),
                      );
                    }
                    final message = messages[index];
                    final mine = message['who'] == 'user';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 15),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: mine
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.start,
                        children: [
                          if (!mine) ...[
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _appPrimaryContainer,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.smart_toy_rounded,
                                size: 17,
                                color: _appPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Column(
                              crossAxisAlignment: mine
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    right: 4,
                                    bottom: 4,
                                  ),
                                  child: Text(
                                    mine ? 'YOU' : 'SHAREKIND HELPER',
                                    style: TextStyle(
                                      color: mine ? _appMuted : _appPrimary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: .8,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: mine ? _appPrimary : _appSurface,
                                    border: mine
                                        ? null
                                        : Border.all(color: _appOutline),
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(19),
                                      topRight: const Radius.circular(19),
                                      bottomLeft: Radius.circular(
                                        mine ? 19 : 5,
                                      ),
                                      bottomRight: Radius.circular(
                                        mine ? 5 : 19,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    message['text'] ?? '',
                                    style: TextStyle(
                                      height: 1.45,
                                      color: mine ? _appOnPrimary : _appText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (mine) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _appPrimaryContainer,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: _appOutline),
                              ),
                              child: Icon(
                                Icons.person_rounded,
                                size: 17,
                                color: _appPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => send(),
                    decoration: InputDecoration(
                      hintText: 'Ask your ShareKind helper…',
                      prefixIcon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 19,
                      ),
                      filled: true,
                      fillColor: _appSurface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: _appOutline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: _appOutline),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: busy || input.text.trim().isEmpty ? null : send,
                  style: IconButton.styleFrom(
                    backgroundColor: _appPrimary,
                    foregroundColor: _appOnPrimary,
                    fixedSize: const Size(50, 50),
                  ),
                  icon: Icon(
                    busy
                        ? Icons.hourglass_top_rounded
                        : Icons.arrow_upward_rounded,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class ErrorPane extends StatelessWidget {
  const ErrorPane({super.key, required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off, size: 48),
        const Text('Could not load data. Check the API connection.'),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}

class EmptyPane extends StatelessWidget {
  const EmptyPane({super.key, required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.volunteer_activism,
          size: 52,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        Text(subtitle),
      ],
    ),
  );
}

String pretty(String s) => s
    .toLowerCase()
    .replaceAll('_', ' ')
    .split(' ')
    .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');
Future<void> _reportPerson(
  BuildContext context,
  int userId,
  String name, {
  int? conversationId,
}) async {
  String reason = 'OTHER';
  final details = TextEditingController();
  final submit = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: Text('Report $name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: reason,
              decoration: const InputDecoration(labelText: 'Reason'),
              items: const [
                DropdownMenuItem(
                  value: 'HARASSMENT',
                  child: Text('Harassment or abuse'),
                ),
                DropdownMenuItem(value: 'FRAUD', child: Text('Fraud or scam')),
                DropdownMenuItem(
                  value: 'INAPPROPRIATE',
                  child: Text('Inappropriate behavior'),
                ),
                DropdownMenuItem(value: 'OTHER', child: Text('Other concern')),
              ],
              onChanged: (value) => update(() => reason = value ?? reason),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: details,
              maxLines: 3,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Tell us what happened',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Send report'),
          ),
        ],
      ),
    ),
  );
  if (submit == true) {
    try {
      await Api.instance.dio.post(
        '/reports',
        data: {
          'reportedUserId': userId,
          'reason': reason,
          'details': details.text.trim(),
          if (conversationId != null) 'conversationId': conversationId,
        },
      );
      if (context.mounted)
        snack(context, 'Report sent to the moderation team.');
    } on DioException catch (e) {
      if (context.mounted)
        snack(
          context,
          e.response?.data?['message']?.toString() ??
              'Could not submit the report.',
        );
    }
  }
  details.dispose();
}

void snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
