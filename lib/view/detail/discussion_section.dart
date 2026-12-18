part of '../media_detail_page.dart';

/// Tab Diskusi (diskusi dan balasan).
mixin _DiscussionMixin on _DetailStateBase, _FeedbackCommonMixin {
  Future<void> _editComment(_Comment comment) async {
    final text = await _editTextDialog(
      title: comment.parentDiscussionId == null
          ? 'Edit diskusi'
          : 'Edit balasan',
      initialText: comment.text,
    );
    if (text == null || !mounted) return;
    try {
      if (comment.parentDiscussionId == null) {
        await _feedback.updateDiscussion(
          mediaKey: widget.media.mediaKey,
          discussionId: comment.id,
          text: text,
        );
      } else {
        await _feedback.updateReply(
          mediaKey: widget.media.mediaKey,
          discussionId: comment.parentDiscussionId!,
          replyId: comment.id,
          text: text,
        );
      }
      if (mounted) _showMessage('Berhasil diperbarui.');
    } catch (e) {
      if (mounted) _showMessage('Gagal mengedit: ${friendlyError(e)}');
    }
  }

  Future<void> _deleteComment(_Comment comment) async {
    final isReply = comment.parentDiscussionId != null;
    if (!await _confirmFeedbackDelete(
          isReply ? 'balasan ini' : 'diskusi ini',
        ) ||
        !mounted) {
      return;
    }
    try {
      if (isReply) {
        await _feedback.deleteReply(
          mediaKey: widget.media.mediaKey,
          discussionId: comment.parentDiscussionId!,
          replyId: comment.id,
        );
      } else {
        await _feedback.deleteDiscussion(
          mediaKey: widget.media.mediaKey,
          discussionId: comment.id,
        );
      }
      if (mounted) {
        _showMessage(
          isReply
              ? 'Balasan berhasil dihapus.'
              : 'Diskusi dan balasannya berhasil dihapus.',
        );
      }
    } catch (e) {
      if (mounted) _showMessage('Gagal menghapus: ${friendlyError(e)}');
    }
  }

  Future<void> _postReply(_Comment c) async {
    final text = _replyController.text.trim();
    final user = FirebaseAuth.instance.currentUser;

    if (text.isEmpty) {
      _showMessage('Balasan tidak boleh kosong.');
      return;
    }

    if (user == null) {
      _showMessage('Silakan login terlebih dahulu.');
      return;
    }

    try {
      await _feedback.addReply(
        mediaKey: widget.media.mediaKey,
        discussionId: c.id,
        uid: user.uid,
        username: _username,
        text: text,
      );

      if (!mounted) return;

      setState(() {
        _replyController.clear();
        _replyingDiscussionId = null;
      });

      _showMessage('Balasan berhasil dikirim.');
    } catch (e) {
      if (mounted) {
        _showMessage('Gagal menyimpan balasan: ${friendlyError(e)}');
      }
    }
  }

  // ----------------------------------------------------------
  // TAB 4: DISCUSSION
  // ----------------------------------------------------------

  Widget _buildDiscussion() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _feedback.discussions(widget.media.mediaKey),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _feedbackError(friendlyError(snapshot.error));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final comments = snapshot.data!.docs
            .map((doc) {
              final d = doc.data();
              final ts = d['createdAt'];
              return _Comment(
                id: doc.id,
                uid: '${d['uid'] ?? ''}',
                user: '${d['username'] ?? 'Pengguna'}',
                text: '${d['text'] ?? ''}',
                date: ts is Timestamp ? ts.toDate() : DateTime.now(),
              );
            })
            .where((c) => _isVisible(c.uid, c.id))
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Mulai diskusi'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _commentController,
                    onTapOutside: _dismissKeyboard,
                    maxLines: 3,
                    cursorColor: Colors.white,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: _inputDecoration(
                      'Tulis komentar atau pertanyaan...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _feedbackBusy ? null : _postComment,
                      style: FilledButton.styleFrom(
                        backgroundColor: blue,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Kirim'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (comments.isEmpty)
              _emptyFeedback('Belum ada diskusi. Mulai percakapan pertama!'),
            for (final c in comments)
              Reveal(key: ValueKey(c.id), child: _commentCard(c)),
          ],
        );
      },
    );
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    final user = FirebaseAuth.instance.currentUser;

    if (text.isEmpty) {
      _showMessage('Komentar tidak boleh kosong.');
      return;
    }

    if (user == null) {
      _showMessage('Silakan login terlebih dahulu.');
      return;
    }

    setState(() => _feedbackBusy = true);

    try {
      await _feedback.addDiscussion(
        mediaKey: widget.media.mediaKey,
        uid: user.uid,
        username: _username,
        text: text,
      );

      if (!mounted) return;

      _commentController.clear();
      _showMessage('Diskusi berhasil dipublikasikan.');
    } catch (e) {
      if (mounted) {
        _showMessage('Gagal menyimpan diskusi: ${friendlyError(e)}');
      }
    } finally {
      if (mounted) {
        setState(() => _feedbackBusy = false);
      }
    }
  }

  Widget _commentCard(_Comment c) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _commentBody(c),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _feedback.replies(widget.media.mediaKey, c.id),
            builder: (context, snapshot) {
              final replyDocs =
                  (snapshot.data?.docs ??
                          const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                      .where(
                        (doc) =>
                            _isVisible('${doc.data()['uid'] ?? ''}', doc.id),
                      )
                      .toList();
              if (replyDocs.isEmpty) {
                return const SizedBox.shrink();
              }

              return Container(
                margin: const EdgeInsets.only(left: 18, top: 10),
                padding: const EdgeInsets.only(left: 14),
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: borderColor, width: 2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final doc in replyDocs)
                      Builder(
                        builder: (_) {
                          final d = doc.data();
                          final ts = d['createdAt'];

                          final reply = _Comment(
                            id: doc.id,
                            uid: '${d['uid'] ?? ''}',
                            user: '${d['username'] ?? 'Pengguna'}',
                            text: '${d['text'] ?? ''}',
                            date: ts is Timestamp
                                ? ts.toDate()
                                : DateTime.now(),
                            parentDiscussionId: c.id,
                          );

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _commentBody(reply, small: true),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                setState(() {
                  if (_replyingDiscussionId == c.id) {
                    _replyingDiscussionId = null;
                  } else {
                    _replyingDiscussionId = c.id;
                  }
                  _replyController.clear();
                });
              },
              child: Text(
                _replyingDiscussionId == c.id ? 'Batal' : 'Balas',
                style: const TextStyle(color: lightBlue, fontSize: 13),
              ),
            ),
          ),
          if (_replyingDiscussionId == c.id)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _replyController,
                    onTapOutside: _dismissKeyboard,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Tulis balasan...'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _postReply(c),
                  style: FilledButton.styleFrom(backgroundColor: blue),
                  child: const Text('Kirim'),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _commentBody(_Comment c, {bool small = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _avatar(c.user, size: small ? 30 : 38, uid: c.uid),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.user,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: small ? 14 : 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(c.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: mutedText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (c.uid == _uid) ...[
                    const SizedBox(width: 4),
                    _ownerMenu(
                      onEdit: () => _editComment(c),
                      onDelete: () => _deleteComment(c),
                    ),
                  ] else if (_uid != null && c.uid.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    _reportMenu(
                      uid: c.uid,
                      username: c.user,
                      onReport: () => _report(
                        type: c.parentDiscussionId == null
                            ? 'discussion'
                            : 'reply',
                        targetId: c.id,
                        targetUid: c.uid,
                        discussionId: c.parentDiscussionId,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                c.text,
                style: const TextStyle(
                  color: softText,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}