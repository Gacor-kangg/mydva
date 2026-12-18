part of '../login_page.dart';

/// State dasar halaman login: field, controller, dan helper bersama.
///
/// Bagian-bagian halaman ada di mixin pada berkas terpisah dan memakai state
/// ini lewat `on _LoginBase`.
abstract class _LoginBase extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  // ============================================================
  // STATE
  // ============================================================

  late final AnimationController _wallController;

  late final MediaRepository _mediaRepository;

  late final AuthController _authController;

  List<List<MediaModel>> _wallColumns = [[], [], []];

  int _movieCount = 0;

  int _seriesCount = 0;

  int _animeCount = 0;

  bool _wallLoading = true;

  String? _wallError;

  _AuthMode _mode = _AuthMode.login;

  bool _loading = false;

  bool _remember = false;

  bool _showPassword = false;

  /// Pesan error per kolom, contoh: _errors['loginId'].
  final Map<String, String> _errors = {};

  /// Pesan info di atas form (misalnya setelah daftar).
  String? _notice;

  // Login
  final TextEditingController _loginId = TextEditingController();

  final TextEditingController _loginPass = TextEditingController();

  // Register
  final TextEditingController _regUser = TextEditingController();

  final TextEditingController _regEmail = TextEditingController();

  final TextEditingController _regPass = TextEditingController();

  final TextEditingController _regConfirm = TextEditingController();

  // Lupa password
  final TextEditingController _forgotEmail = TextEditingController();

  // ============================================================
  // AKSI
  // ============================================================

  void _setMode(_AuthMode mode, {String? notice}) {
    setState(() {
      _mode = mode;
      _notice = notice;
      _errors.clear();
      _showPassword = false;
      _loading = false;
    });
  }

  void _clearError(String key) {
    if (_errors.containsKey(key)) {
      setState(() => _errors.remove(key));
    }
  }

  bool _validEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }
}
