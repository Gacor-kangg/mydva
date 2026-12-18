part of '../media_detail_page.dart';

/// Dialog dan menu yang dipakai bersama oleh tab Review dan Diskusi
/// (edit, hapus, laporkan, blokir).
mixin _FeedbackCommonMixin on _DetailStateBase {
  Future<String?> _editTextDialog({
    required String title,
    required String initialText,
  }) async {
    // Controller dimiliki oleh _EditTextDialog (di-dispose oleh State-nya),
    // sehingga aman saat animasi tutup dialog masih berjalan.
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _EditTextDialog(
        title: title,
        initialText: initialText,
        decoration: _inputDecoration('Tulis perubahan...'),
      ),
    );
    if (result != null && result.trim().isEmpty) {
      _showMessage('Isi tidak boleh kosong.');
      return null;
    }
    return result;
  }

  Future<bool> _confirmFeedbackDelete(String label) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panelColor,
          title: const Text(
            'Konfirmasi hapus',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            'Yakin ingin menghapus $label?',
            style: const TextStyle(color: softText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Hapus'),
            ),
          ],
        ),
      ) ??
      false;

  Widget _ownerMenu({
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) => SizedBox(
    width: 32,
    height: 32,
    child: PopupMenuButton<String>(
      tooltip: 'Kelola',
      color: cardColor,
      padding: EdgeInsets.zero,
      iconSize: 20,
      splashRadius: 18,
      offset: const Offset(0, 34),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: borderColor),
      ),
      icon: const Icon(Icons.more_vert, color: mutedText, size: 20),
      onSelected: (value) {
        if (value == 'edit') onEdit();
        if (value == 'delete') onDelete();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
              SizedBox(width: 10),
              Text('Edit', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18, color: Color(0xFFE57373)),
              SizedBox(width: 10),
              Text('Hapus', style: TextStyle(color: Color(0xFFE57373))),
            ],
          ),
        ),
      ],
    ),
  );

  /// Menu untuk konten milik orang lain: laporkan atau blokir penulisnya.
  Widget _reportMenu({
    required String uid,
    required String username,
    required VoidCallback onReport,
  }) => SizedBox(
    width: 32,
    height: 32,
    child: PopupMenuButton<String>(
      tooltip: 'Opsi',
      color: cardColor,
      padding: EdgeInsets.zero,
      iconSize: 20,
      splashRadius: 18,
      offset: const Offset(0, 34),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: borderColor),
      ),
      icon: const Icon(Icons.more_vert, color: mutedText, size: 20),
      onSelected: (value) {
        if (value == 'report') onReport();
        if (value == 'block') _blockUser(uid, username);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'report',
          child: Row(
            children: [
              Icon(Icons.flag_outlined, size: 18, color: Colors.white70),
              SizedBox(width: 10),
              Text('Laporkan', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'block',
          child: Row(
            children: [
              Icon(Icons.block, size: 18, color: Color(0xFFE57373)),
              SizedBox(width: 10),
              Text(
                'Blokir pengguna',
                style: TextStyle(color: Color(0xFFE57373)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _report({
    required String type,
    required String targetId,
    required String targetUid,
    String? discussionId,
  }) async {
    final result = await showDialog<ReportResult>(
      context: context,
      builder: (_) => const ReportDialog(),
    );
    if (result == null) return;

    try {
      await _moderation.reportContent(
        mediaKey: widget.media.mediaKey,
        targetType: type,
        targetId: targetId,
        targetUid: targetUid,
        discussionId: discussionId,
        reason: result.reason,
        details: result.details,
      );
      _showMessage(
        'Laporan terkirim. Konten ini disembunyikan dari tampilan Anda.',
      );
    } catch (error) {
      _showMessage('Gagal mengirim laporan: ${friendlyError(error)}');
    }
  }

  Future<void> _blockUser(String uid, String username) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panelColor,
        title: Text(
          'Blokir $username?',
          style: const TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Review, diskusi, dan balasan dari pengguna ini tidak akan '
          'ditampilkan lagi. Anda bisa membuka blokir kapan saja lewat '
          'Pengaturan.',
          style: TextStyle(color: Color(0xFFB8B8BD), height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF963434),
            ),
            child: const Text('Blokir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _moderation.blockUser(uid: uid, username: username);
      _showMessage('$username diblokir. Kelola di Pengaturan.');
    } catch (error) {
      _showMessage('Gagal memblokir pengguna: ${friendlyError(error)}');
    }
  }

  Widget _feedbackError(String e) => Padding(
    padding: const EdgeInsets.all(18),
    child: Text(
      'Gagal memuat data: ${friendlyError(e)}',
      style: const TextStyle(color: Colors.redAccent),
    ),
  );

  Widget _emptyFeedback(String t) => Padding(
    padding: const EdgeInsets.all(18),
    child: Center(
      child: Text(
        t,
        textAlign: TextAlign.center,
        style: const TextStyle(color: mutedText),
      ),
    ),
  );
}
