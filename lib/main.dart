import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/auth_service.dart';
import 'services/store_settings_service.dart';
import 'services/thermal_printer_service.dart';
import 'pages/login_page.dart';
import 'pages/setup_store_page.dart';
import 'pages/main_navigation_page.dart';

// Global navigator key untuk navigate dari shared intent
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    await Firebase.initializeApp();
    print('Firebase initialized successfully');
  } catch (e) {
    print('Error initializing Firebase: $e');
    print(
      'Note: Setup Firebase config terlebih dahulu. Lihat FIREBASE_SETUP.md',
    );
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Struk Printer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

// Splash screen untuk check authentication status
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final _authService = AuthService();
  final _settingsService = StoreSettingsService();
  final _thermalPrinterService = ThermalPrinterService();
  static const platform = MethodChannel(
    'com.akademicoding.struk_printer/share',
  );

  @override
  void initState() {
    super.initState();
    _checkAuthentication();
    _initSharingIntent();
    _requestBluetoothPermissions();
  }

  void _initSharingIntent() async {
    // Check if app was opened with a shared image
    await Future.delayed(const Duration(milliseconds: 500));
    try {
      final String? sharedImagePath = await platform.invokeMethod(
        'getSharedImage',
      );
      if (sharedImagePath != null && sharedImagePath.isNotEmpty) {
        // Save to shared preferences instead of navigating immediately
        await _settingsService.saveSharedImagePath(sharedImagePath);
      }
    } catch (e) {
      print('Error getting shared image: $e');
    }
  }

  Future<void> _requestBluetoothPermissions() async {
    try {
      // Request Bluetooth permissions for thermal printer support
      await _thermalPrinterService.requestBluetoothPermissions();
    } catch (e) {
      print('Bluetooth permission request error: $e');
      // Don't block app startup if permission fails
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _checkAuthentication() async {
    // Delay sebentar untuk splash effect
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // Check apakah user sudah login
    final isLoggedIn = _authService.isUserLoggedIn();

    if (isLoggedIn) {
      // Check apakah sudah setup toko dengan mengambil data dari Firestore
      final storeSettings = await _settingsService.getSettings();

      if (storeSettings != null) {
        // Sudah login & sudah setup toko -> simpan flag local dan ke main navigation
        await _settingsService.saveLocalRegistrationFlag(true);

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const MainNavigationPage()),
        );
      } else {
        // Sudah login tapi belum setup toko -> ke setup store page
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const SetupStorePage()),
        );
      }
    } else {
      // Belum login -> ke login page
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App logo from assets - circular shape
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback to icon if image not found
                    return Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.receipt_long,
                        size: 60,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Struk Printer',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
