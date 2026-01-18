import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/auth_service.dart';
import 'services/store_settings_service.dart';
import 'pages/registration_page.dart';
import 'pages/main_navigation_page.dart';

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

  @override
  void initState() {
    super.initState();
    _checkAuthentication();
  }

  Future<void> _checkAuthentication() async {
    // Delay sebentar untuk splash effect
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // Check apakah user sudah login
    final isLoggedIn = _authService.isUserLoggedIn();

    if (isLoggedIn) {
      // Check apakah sudah setup toko
      final isRegistered = await _settingsService.isRegistered();

      if (isRegistered) {
        // Sudah login & sudah setup toko -> ke main navigation
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const MainNavigationPage()),
        );
      } else {
        // Sudah login tapi belum setup toko -> ke registration page
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const RegistrationPage()),
        );
      }
    } else {
      // Belum login -> ke registration page
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const RegistrationPage()),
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
            Icon(
              Icons.receipt_long,
              size: 100,
              color: Theme.of(context).colorScheme.primary,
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
