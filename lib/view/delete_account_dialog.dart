import 'package:material_ui/material_ui.dart';

import '../services/account_service.dart';
import 'app_colors.dart';

class DeleteAccountRequest {
  const DeleteAccountRequest(this.password);

  /// Password untuk autentikasi ulang (kosong untuk akun Google).
  final String password;
}

/// Konfirmasi hapus akun. Pengguna harus mengetik HAPUS, dan memasukkan
/// password bila masuk dengan email. Controller teks dimiliki oleh State dialog.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key, required this.method});

  final SignInMethod method;

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  static const String _keyword = 'HAPUS';
  static const Color _danger = Color(0xFFE57373);

  final TextEditingController _confirm = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _obscure = true;

  bool get _needsPassword => widget.method == SignInMethod.password;

  bool get _canSubmit =>
      _confirm.text.trim().toUpperCase() == _keyword &&
      (!_needsPassword || _password.text.isNotEmpty);

  @override
  void dispose() {
    _confirm.dispose();
    _password.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.mutedText),
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: const Text(
        'Hapus akun?',
        style: TextStyle(color: Colors.white),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tindakan ini permanen dan tidak bisa dibatalkan. Yang akan dihapus:',
                style: TextStyle(color: Colors.white70, height: 1.5),
              ),
              const SizedBox(height: 8),
              for (final item in const [
                'Akun dan profil Anda',
                'Seluruh My List dan riwayatnya',
                'Review, diskusi, balasan, dan rating Anda',
                'Daftar blokir dan konten yang Anda sembunyikan',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '•  $item',
                    style: const TextStyle(color: AppColors.mutedText),
                  ),
                ),
              const SizedBox(height: 18),
              if (_needsPassword) ...[
                TextField(
                  controller: _password,
                  obscureText: _obscure,
                  style: const TextStyle(color: Colors.white),
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration('Password saat ini').copyWith(
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                        color: AppColors.mutedText,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ] else
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Anda akan diminta memilih akun Google untuk konfirmasi.',
                    style: TextStyle(color: AppColors.mutedText, fontSize: 13),
                  ),
                ),
              TextField(
                controller: _confirm,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => setState(() {}),
                decoration: _decoration('Ketik $_keyword untuk melanjutkan'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _canSubmit
              ? () => Navigator.pop(
                    context,
                    DeleteAccountRequest(_password.text),
                  )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF963434),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF3A2424),
          ),
          child: const Text('Hapus akun', style: TextStyle(color: _danger)),
        ),
      ],
    );
  }
}
