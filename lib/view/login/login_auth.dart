part of '../login_page.dart';

/// Proses masuk, daftar, lupa password, dan login Google.
mixin _LoginAuthMixin on _LoginBase {
  // ----------------------------------------------------------
  // FIREBASE AUTHENTICATION
  // ----------------------------------------------------------

  Future<String?> _authenticate(String email, String password) {
    return _authController.signIn(email: email, password: password);
  }

  Future<String?> _registerAccount(
    String username,
    String email,
    String password,
  ) {
    return _authController.register(
      username: username,
      email: email,
      password: password,
    );
  }

  Future<String?> _sendResetLink(String email) {
    return _authController.sendPasswordResetEmail(email);
  }

  Future<void> _submitGoogleLogin() async {
    setState(() {
      _errors.clear();
      _notice = null;
      _loading = true;
    });

    final error = await _authController.signInWithGoogle();
    if (!mounted) return;

    if (error != null) {
      setState(() {
        _loading = false;
        _notice = error;
      });
    }
  }

  Future<void> _submitLogin() async {
    final id = _loginId.text.trim();
    final pass = _loginPass.text;

    final errors = <String, String>{};
    if (id.isEmpty) errors['loginId'] = 'Masukkan email';
    if (pass.isEmpty) errors['loginPass'] = 'Masukkan password';

    if (errors.isNotEmpty) {
      setState(() {
        _errors
          ..clear()
          ..addAll(errors);
      });
      return;
    }

    setState(() {
      _errors.clear();
      _notice = null;
      _loading = true;
    });

    final error = await _authenticate(id, pass);
    if (!mounted) return;

    if (error != null) {
      setState(() {
        _loading = false;
        _errors['loginPass'] = error;
      });
      return;
    }

    // AuthGate akan berpindah ke HomePage saat Firebase mengubah status login.
  }

  Future<void> _submitRegister() async {
    final user = _regUser.text.trim();
    final email = _regEmail.text.trim();
    final pass = _regPass.text;
    final confirm = _regConfirm.text;

    final errors = <String, String>{};
    if (user.length < 3) errors['regUser'] = 'Username minimal 3 karakter';
    if (!_validEmail(email)) errors['regEmail'] = 'Masukkan email yang valid';
    if (pass.length < 6) errors['regPass'] = 'Password minimal 6 karakter';
    if (confirm != pass) errors['regConfirm'] = 'Password tidak sama';

    if (errors.isNotEmpty) {
      setState(() {
        _errors
          ..clear()
          ..addAll(errors);
      });
      return;
    }

    setState(() {
      _errors.clear();
      _loading = true;
    });

    final error = await _registerAccount(user, email, pass);
    if (!mounted) return;

    if (error != null) {
      setState(() {
        _loading = false;
        _errors['regEmail'] = error;
      });
      return;
    }

    _loginId.text = email;
    _loginPass.clear();
    _setMode(_AuthMode.login, notice: 'Akun dibuat. Silakan masuk.');
  }

  Future<void> _submitForgot() async {
    final email = _forgotEmail.text.trim();

    if (!_validEmail(email)) {
      setState(() {
        _errors
          ..clear()
          ..['forgotEmail'] = 'Masukkan email yang valid';
      });
      return;
    }

    setState(() {
      _errors.clear();
      _loading = true;
    });

    final error = await _sendResetLink(email);
    if (!mounted) return;

    if (error != null) {
      setState(() {
        _loading = false;
        _errors['forgotEmail'] = error;
      });
      return;
    }

    _loginId.text = email;
    _setMode(
      _AuthMode.login,
      notice: 'Link untuk mengatur ulang password dikirim ke $email.',
    );
  }

  void _openAbout() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AboutApplicationPage()),
    );
  }
}
