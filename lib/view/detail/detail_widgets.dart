part of '../media_detail_page.dart';

class _EditTextDialog extends StatefulWidget {
  const _EditTextDialog({
    required this.title,
    required this.initialText,
    required this.decoration,
  });

  final String title;
  final String initialText;
  final InputDecoration decoration;

  @override
  State<_EditTextDialog> createState() => _EditTextDialogState();
}

class _EditTextDialogState extends State<_EditTextDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: panelColor,
      title: Text(widget.title, style: const TextStyle(color: Colors.white)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
        style: const TextStyle(color: Colors.white),
        decoration: widget.decoration,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          style: FilledButton.styleFrom(backgroundColor: blue),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _UserPhotoAvatar extends StatefulWidget {
  const _UserPhotoAvatar({
    super.key,
    required this.uid,
    required this.size,
    required this.service,
    required this.cache,
    required this.fallback,
  });

  final String uid;
  final double size;
  final UserService service;
  final Map<String, String?> cache;
  final Widget fallback;

  @override
  State<_UserPhotoAvatar> createState() => _UserPhotoAvatarState();
}

class _UserPhotoAvatarState extends State<_UserPhotoAvatar> {
  StreamSubscription<String?>? _subscription;
  String? _url;

  @override
  void initState() {
    super.initState();
    _url = widget.cache[widget.uid];
    _listen();
  }

  @override
  void didUpdateWidget(covariant _UserPhotoAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _subscription?.cancel();
      _url = widget.cache[widget.uid];
      _listen();
    }
  }

  void _listen() {
    final uid = widget.uid;
    _subscription = widget.service.watchPublicPhotoUrl(uid).listen((url) {
      widget.cache[uid] = url;
      if (mounted && uid == widget.uid) {
        setState(() => _url = url);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = _url?.trim();
    if (url == null || url.isEmpty) return widget.fallback;

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        placeholder: (_, _) => widget.fallback,
        errorWidget: (_, _, _) => widget.fallback,
      ),
    );
  }
}
