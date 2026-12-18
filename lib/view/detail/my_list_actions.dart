part of '../media_detail_page.dart';

/// Memuat, menyimpan, dan menghapus entri My List serta progres episode.
mixin _MyListMixin on _DetailStateBase {
  void _handleProgressFocus() {
    if (!mounted) return;

    if (!_progressFocus.hasFocus && _editingProgress) {
      _commitProgress();
    }
  }

  Future<void> _loadMyList() async {
    final entry = await _myListController.load(
      widget.media,
      onError: (message) {
        if (mounted) _showMessage(message);
      },
    );

    if (!mounted) return;

    setState(() {
      _loadingList = false;
      if (entry != null) {
        _inList = true;
        _saved = true;
        _status = _statuses.contains(entry.status) ? entry.status : null;
        _myScore = entry.score;
        _progress = entry.progress;
      }
    });
  }

  void _startEditProgress() {
    _progressController.text = '$_progress';
    _progressController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _progressController.text.length,
    );
    setState(() => _editingProgress = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _progressFocus.requestFocus();
    });
  }

  void _commitProgress() {
    if (!_editingProgress) return;

    final max = _maxEpisodes;
    var value = int.tryParse(_progressController.text.trim()) ?? _progress;
    if (value < 0) value = 0;
    if (max != null && value > max) value = max;

    setState(() {
      _editingProgress = false;
      if (value != _progress) {
        _progress = value;
        _saved = false;
      }
    });
  }

  Future<void> _loadUsername() async {
    final name = await _userRepository.getCurrentUsername();
    if (!mounted) return;
    setState(() => _username = name);
  }

  Future<void> _saveToMyList() async {
    final status = _status;

    if (status == null) {
      _showMessage('Pilih status dulu sebelum menyimpan.');
      return;
    }

    final uid = _uid;

    if (uid == null) {
      _showMessage('Silakan login terlebih dahulu.');
      return;
    }

    setState(() => _saving = true);

    final error = await _myListController.save(
      media: widget.media,
      status: status,
      score: _myScore,
      progress: _progress,
      totalEpisodes: _maxEpisodes,
    );

    if (!mounted) return;

    if (error != null) {
      setState(() => _saving = false);
      _showMessage(error);
      return;
    }

    try {
      await _feedback.updateMyReviewScore(
        mediaKey: widget.media.mediaKey,
        uid: uid,
        score: _myScore,
      );
      await _feedback.setMyRating(
        mediaKey: widget.media.mediaKey,
        uid: uid,
        score: _myScore,
      );

      if (!mounted) return;

      setState(() {
        _saving = false;
        _saved = true;
        _inList = true;
      });

      _showMessage('My List dan skor review berhasil diperbarui.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _saving = false;
        _saved = true;
        _inList = true;
      });

      _showMessage(
        'My List tersimpan, tetapi skor review gagal diperbarui: ${friendlyError(e)}',
      );
    }
  }

  Future<void> _removeFromMyList() async {
    setState(() => _saving = true);

    final error = await _myListController.remove(widget.media);

    if (!mounted) return;

    setState(() {
      _saving = false;
      if (error == null) {
        _inList = false;
        _saved = false;
        _status = null;
        _myScore = null;
        _progress = 0;
      }
    });
    _showMessage(error ?? 'Dihapus dari My List.');
  }
}
