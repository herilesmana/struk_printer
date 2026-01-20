import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/store_settings_service.dart';
import 'home_page.dart';
import 'create_transaction_page.dart';
import 'report_page.dart';
import 'about_page.dart';
import 'login_page.dart';

class MainNavigationPage extends StatefulWidget {
  const MainNavigationPage({super.key});

  @override
  State<MainNavigationPage> createState() => _MainNavigationPageState();
}

class _MainNavigationPageState extends State<MainNavigationPage> {
  int _currentIndex = 1; // Default ke Buat Transaksi
  final _authService = AuthService();
  final _settingsService = StoreSettingsService();

  final List<Widget> _pages = [
    const HomePage(),
    const CreateTransactionPage(),
    const ReportPage(),
    const AboutPage(),
  ];

  @override
  void initState() {
    super.initState();
    _checkSharedImage();
  }

  Future<void> _checkSharedImage() async {
    // Check if there's a shared image waiting to be processed
    await Future.delayed(const Duration(milliseconds: 300));
    final sharedImagePath = await _settingsService.getSharedImagePath();
    if (sharedImagePath != null && sharedImagePath.isNotEmpty && mounted) {
      // Clear the saved path
      await _settingsService.clearSharedImagePath();

      // Navigate to create transaction page with the shared image
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) =>
              CreateTransactionPage(initialImagePath: sharedImagePath),
        ),
      );
    }
  }

  void _onTabTapped(int index) {
    if (index == 4) {
      // Logout tapped
      _handleLogout();
    } else {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  Future<void> _handleLogout() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Apakah Anda yakin ingin keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Logout'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        // Show loading
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) =>
                const Center(child: CircularProgressIndicator()),
          );
        }

        // Clear local settings
        await _settingsService.clearSettings();

        // Sign out from Firebase
        await _authService.signOut();

        if (mounted) {
          // Close loading dialog
          Navigator.of(context).pop();

          // Navigate to login page
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginPage()),
            (route) => false,
          );

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Berhasil logout'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          // Close loading dialog
          Navigator.of(context).pop();

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Buat Transaksi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Laporan',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.info), label: 'About'),
          BottomNavigationBarItem(icon: Icon(Icons.logout), label: 'Logout'),
        ],
      ),
    );
  }
}
