import 'package:material_ui/material_ui.dart';

import '../services/moderation_service.dart';
import 'app_colors.dart';

class ReportResult {
  const ReportResult(this.reason, this.details);

  final ReportReason reason;
  final String details;
}

/// Dialog untuk memilih alasan laporan. Mengembalikan [ReportResult], atau
/// null bila dibatalkan. Controller teks dimiliki dan dibuang oleh State dialog.
class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key});

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  final TextEditingController _details = TextEditingController();
  ReportReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: const Text(
        'Laporkan konten',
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
                'Pilih alasan laporan:',
                style: TextStyle(color: AppColors.mutedText, fontSize: 13),
              ),
              const SizedBox(height: 8),
              for (final reason in ReportReason.values)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _reason = reason),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          _reason == reason
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: _reason == reason
                              ? AppColors.lightBlue
                              : AppColors.mutedText,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reason.label,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _details,
                maxLength: 300,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Keterangan tambahan (opsional)',
                  hintStyle: const TextStyle(color: AppColors.mutedText),
                  counterStyle: const TextStyle(color: AppColors.mutedText),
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
                ),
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
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(
                    context,
                    ReportResult(_reason!, _details.text.trim()),
                  ),
          style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
          child: const Text('Laporkan'),
        ),
      ],
    );
  }
}
