import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/auth_controller.dart';
import '../repositories/auth_repository.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_page.dart';
import 'login_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  late final Stream<User?> _authStream = _controller.authStateChanges();
  final AuthController _controller = AuthController(
    repository: AuthRepository(service: AuthService()),
  );
  final UserService _userService = UserService();
  bool _sessionDialogShowing = false;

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
    // Saat pengguna kembali ke aplikasi (mis. setelah membuka link verifikasi
    // email), segarkan data akun agar email baru langsung terbaca.
    if (state == AppLifecycleState.resumed) {
      _refreshAccount();
    }
  }

  Future<void> _refreshAccount() async {
    final result = await _userService.refreshCurrentUser();
    if (!mounted || result.status != AccountRefreshStatus.sessionExpired) {
      return;
    }
    await _showReloginDialog(result.newEmail);
  }

  Future<void> _showReloginDialog(String? newEmail) async {
    if (_sessionDialogShowing) return;
    _sessionDialogShowing = true;
    final navigator = Navigator.of(context);

    final emailChanged = newEmail != null && newEmail.isNotEmpty;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: const Color(0xFF151516),
          title: Text(
            emailChanged ? 'Email berhasil diganti' : 'Silakan login ulang',
            style: const TextStyle(color: Colors.white),
          ),
          content: Text(
            emailChanged
                ? 'Email akun Anda kini $newEmail. Demi keamanan, silakan '
                    'login ulang menggunakan email baru tersebut.'
                : 'Sesi Anda telah berakhir. Silakan login ulang untuk '
                    'melanjutkan.',
            style: const TextStyle(color: Color(0xFFB8B8BD), height: 1.5),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Login ulang'),
            ),
          ],
        ),
      ),
    );

    _sessionDialogShowing = false;
    (await SharedPreferences.getInstance()).remove('pending_email_change');
    await _controller.signOut();

    // AuthGate adalah halaman dasar. Tutup semua halaman yang menumpuk di
    // atasnya (Settings, Profile, Detail, dll.) agar yang tampil LoginPage.
    navigator.popUntil((route) => route.isFirst);
  }

    @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.registering,
      builder: (context, registering, _) {
        return StreamBuilder<User?>(
          stream: _authStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            // Saat mendaftar, tetap di LoginPage walau akun baru sempat login.
            if (registering || snapshot.hasError) return const LoginPage();

            return snapshot.data == null
                ? const LoginPage()
                : const HomePage();
          },
        );
      },
    );
  }
}