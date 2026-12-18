part of '../login_page.dart';

/// Panel formulir: pengalih mode, form masuk, daftar, dan lupa password.
mixin _LoginFormMixin on _LoginBase, _LoginAuthMixin {
  // ============================================================
  // PANEL FORM
  // ============================================================

  Widget _buildFormPanel({required bool wide}) {
    final form = _buildSwitcher();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Reveal(
            delay: const Duration(milliseconds: 150),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (wide)
                  form
                else
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xF2151516),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: form,
                  ),
                const SizedBox(height: 18),
                TextButton(
                  onPressed: _openAbout,
                  child: const Text(
                    'Tentang aplikasi',
                    style: TextStyle(color: AppColors.mutedText, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Isi form berganti dengan fade saat pindah login / daftar / lupa password.
  Widget _buildSwitcher() {
    final Widget content;

    switch (_mode) {
      case _AuthMode.login:
        content = _buildLoginForm();
        break;
      case _AuthMode.register:
        content = _buildRegisterForm();
        break;
      case _AuthMode.forgot:
        content = _buildForgotForm();
        break;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.topLeft,
          children: [
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.02),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: SizedBox(
        key: ValueKey(_mode),
        width: double.infinity,
        child: content,
      ),
    );
  }

  // ----------------------------------------------------------
  // FORM: LOGIN
  // ----------------------------------------------------------

  Widget _buildLoginForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          'Selamat datang kembali',
          'Masuk untuk melihat daftar dan progresmu.',
        ),
        _noticeBox(),
        _AuthField(
          label: 'Email',
          controller: _loginId,
          error: _errors['loginId'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError('loginId'),
        ),
        const SizedBox(height: 14),
        _AuthField(
          label: 'Password',
          controller: _loginPass,
          obscure: !_showPassword,
          onToggleObscure: () => setState(() => _showPassword = !_showPassword),
          error: _errors['loginPass'],
          onChanged: (_) => _clearError('loginPass'),
          onSubmitted: (_) => _submitLogin(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _ToggleChip(
              label: 'Ingat saya',
              selected: _remember,
              onTap: () => setState(() => _remember = !_remember),
            ),
            const Spacer(),
            _linkButton('Lupa password?', () => _setMode(_AuthMode.forgot)),
          ],
        ),
        const SizedBox(height: 18),
        _PrimaryButton(
          label: 'Masuk',
          loading: _loading,
          onPressed: _submitLogin,
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loading ? null : _submitGoogleLogin,
            icon: const Icon(Icons.g_mobiledata, size: 26),
            label: const Text('Lanjutkan dengan Google'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withOpacity(0.24)),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _footer(
          'Belum punya akun?',
          'Daftar',
          () => _setMode(_AuthMode.register),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // FORM: DAFTAR
  // ----------------------------------------------------------

  Widget _buildRegisterForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          'Buat akun baru',
          'Simpan daftar tontonan dan progresmu di satu tempat.',
        ),
        _AuthField(
          label: 'Username',
          controller: _regUser,
          error: _errors['regUser'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError('regUser'),
        ),
        const SizedBox(height: 14),
        _AuthField(
          label: 'Email',
          controller: _regEmail,
          hint: 'nama@email.com',
          keyboardType: TextInputType.emailAddress,
          error: _errors['regEmail'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError('regEmail'),
        ),
        const SizedBox(height: 14),
        _AuthField(
          label: 'Password',
          controller: _regPass,
          obscure: !_showPassword,
          onToggleObscure: () => setState(() => _showPassword = !_showPassword),
          error: _errors['regPass'],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError('regPass'),
        ),
        const SizedBox(height: 14),
        _AuthField(
          label: 'Ulangi password',
          controller: _regConfirm,
          obscure: !_showPassword,
          error: _errors['regConfirm'],
          onChanged: (_) => _clearError('regConfirm'),
          onSubmitted: (_) => _submitRegister(),
        ),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: 'Daftar',
          loading: _loading,
          onPressed: _submitRegister,
        ),
        const SizedBox(height: 16),
        _footer('Sudah punya akun?', 'Masuk', () => _setMode(_AuthMode.login)),
      ],
    );
  }

  // ----------------------------------------------------------
  // FORM: LUPA PASSWORD
  // ----------------------------------------------------------

  Widget _buildForgotForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          'Atur ulang password',
          'Masukkan email akunmu. Kami akan mengirim link untuk membuat password baru.',
        ),
        _AuthField(
          label: 'Email',
          controller: _forgotEmail,
          hint: 'nama@email.com',
          keyboardType: TextInputType.emailAddress,
          error: _errors['forgotEmail'],
          onChanged: (_) => _clearError('forgotEmail'),
          onSubmitted: (_) => _submitForgot(),
        ),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: 'Kirim link reset',
          loading: _loading,
          onPressed: _submitForgot,
        ),
        const SizedBox(height: 16),
        _footer('Ingat passwordmu?', 'Kembali masuk', () {
          _setMode(_AuthMode.login);
        }),
      ],
    );
  }

  // ----------------------------------------------------------
  // BAGIAN KECIL
  // ----------------------------------------------------------

  Widget _header(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _noticeBox() {
    if (_notice == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x224A6FC3),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x664A6FC3)),
      ),
      child: Text(
        _notice!,
        style: const TextStyle(
          color: AppColors.lightBlue,
          fontSize: 13,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _linkButton(String text, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.lightBlue, fontSize: 13),
      ),
    );
  }

  Widget _footer(String text, String linkText, VoidCallback onTap) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          text,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 13),
        ),
        const SizedBox(width: 2),
        _linkButton(linkText, onTap),
      ],
    );
  }
}
