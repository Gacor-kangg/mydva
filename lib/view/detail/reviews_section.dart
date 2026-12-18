part of '../media_detail_page.dart';

/// Tab Review.
mixin _ReviewsMixin on _DetailStateBase, _FeedbackCommonMixin {
  Widget _buildReviews() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _feedback.reviews(widget.media.mediaKey),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _feedbackError(friendlyError(snapshot.error));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final reviews = snapshot.data!.docs
            .map((doc) {
              final d = doc.data();
              final voters = List<String>.from(d['helpfulBy'] ?? const []);
              final ts = d['createdAt'];
              return _Review(
                id: doc.id,
                uid: '${d['uid'] ?? ''}',
                user: '${d['username'] ?? 'Pengguna'}',
                text: '${d['text'] ?? ''}',
                score: (d['score'] as num?)?.toInt(),
                date: ts is Timestamp ? ts.toDate() : DateTime.now(),
                spoiler: d['spoiler'] == true,
                helpful: voters.length,
                helpedByMe: _uid != null && voters.contains(_uid),
              );
            })
            .where((r) => _isVisible(r.uid, r.id))
            .toList();
        if (_sort == 'Most Helpful') {
          reviews.sort((a, b) => b.helpful.compareTo(a.helpful));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Tulis review'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reviewController,
                    onTapOutside: _dismissKeyboard,
                    maxLines: 4,
                    cursorColor: Colors.white,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: _inputDecoration(
                      'Tulis review kamu di sini...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _choiceChip(
                        label: 'Mengandung spoiler',
                        selected: _newReviewSpoiler,
                        onTap: () => setState(
                          () => _newReviewSpoiler = !_newReviewSpoiler,
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _feedbackBusy ? null : _postReview,
                        style: FilledButton.styleFrom(
                          backgroundColor: blue,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Kirim Review'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'Urutkan',
                  style: TextStyle(color: mutedText, fontSize: 13),
                ),
                const SizedBox(width: 10),
                for (final option in const ['Most Helpful', 'Newest']) ...[
                  _choiceChip(
                    label: Labels.sort(option),
                    selected: _sort == option,
                    onTap: () => setState(() => _sort = option),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 14),
            if (reviews.isEmpty)
              _emptyFeedback(
                'Belum ada review. Jadilah yang pertama memberikan review.',
              ),
            for (final review in reviews)
              Reveal(key: ValueKey(review.id), child: _reviewCard(review)),
          ],
        );
      },
    );
  }

  Future<void> _postReview() async {
    final text = _reviewController.text.trim();
    final user = FirebaseAuth.instance.currentUser;
    if (text.isEmpty) {
      _showMessage('Review tidak boleh kosong.');
      return;
    }
    if (user == null) {
      _showMessage('Silakan login terlebih dahulu.');
      return;
    }
    setState(() => _feedbackBusy = true);
    try {
      await _feedback.addReview(
        mediaKey: widget.media.mediaKey,
        uid: user.uid,
        username: _username,
        text: text,
        spoiler: _newReviewSpoiler,
        score: _myScore,
      );
      if (!mounted) return;
      _reviewController.clear();
      if (mounted) setState(() => _newReviewSpoiler = false);
      if (mounted) _showMessage('Review berhasil dipublikasikan.');
    } catch (e) {
      if (mounted) _showMessage('Gagal menyimpan review: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _feedbackBusy = false);
    }
  }

  Future<void> _editReview(_Review review) async {
    final text = await _editTextDialog(
      title: 'Edit review',
      initialText: review.text,
    );
    if (text == null || !mounted) return;
    try {
      await _feedback.updateReview(
        mediaKey: widget.media.mediaKey,
        reviewId: review.id,
        text: text,
        spoiler: review.spoiler,
        score: review.score,
      );
      if (mounted) _showMessage('Review berhasil diperbarui.');
    } catch (e) {
      if (mounted) _showMessage('Gagal mengedit review: ${friendlyError(e)}');
    }
  }

  Future<void> _deleteReview(_Review review) async {
    if (!await _confirmFeedbackDelete('review ini') || !mounted) return;
    try {
      await _feedback.deleteReview(
        mediaKey: widget.media.mediaKey,
        reviewId: review.id,
      );
      if (mounted) _showMessage('Review berhasil dihapus.');
    } catch (e) {
      if (mounted) _showMessage('Gagal menghapus review: ${friendlyError(e)}');
    }
  }

  Widget _reviewCard(_Review r) {
    final long = r.text.length > 220;
    final hidden = r.spoiler && !_revealedSpoilerIds.contains(r.id);
    final expanded = _expandedReviewIds.contains(r.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _avatar(r.user, uid: r.uid),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.user,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(r.date),
                        style: const TextStyle(color: mutedText, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (r.score != null)
                  Container(
                    width: 46,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      '${r.score}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                if (r.uid == _uid) ...[
                  const SizedBox(width: 4),
                  _ownerMenu(
                    onEdit: () => _editReview(r),
                    onDelete: () => _deleteReview(r),
                  ),
                ] else if (_uid != null && r.uid.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  _reportMenu(
                    uid: r.uid,
                    username: r.user,
                    onReport: () => _report(
                      type: 'review',
                      targetId: r.id,
                      targetUid: r.uid,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // ISI REVIEW (spoiler disembunyikan dulu)
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: hidden
                  ? Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Review ini mengandung spoiler.',
                            style: TextStyle(color: mutedText, fontSize: 14),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _revealedSpoilerIds.add(r.id)),
                          child: const Text(
                            'Tampilkan',
                            style: TextStyle(color: lightBlue),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.text,
                          maxLines: expanded ? null : 4,
                          overflow: expanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: softText,
                            fontSize: 14,
                            height: 1.55,
                          ),
                        ),
                        if (long || r.spoiler)
                          Row(
                            children: [
                              if (long)
                                TextButton(
                                  onPressed: () => setState(() {
                                    if (!_expandedReviewIds.add(r.id)) {
                                      _expandedReviewIds.remove(r.id);
                                    }
                                  }),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 30),
                                  ),
                                  child: Text(
                                    expanded ? 'Lebih sedikit' : 'Selengkapnya',
                                    style: const TextStyle(color: lightBlue),
                                  ),
                                ),
                              if (long && r.spoiler) const SizedBox(width: 16),
                              if (r.spoiler)
                                TextButton(
                                  onPressed: () => setState(
                                    () => _revealedSpoilerIds.remove(r.id),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 30),
                                  ),
                                  child: const Text(
                                    'Sembunyikan',
                                    style: TextStyle(color: lightBlue),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
            ),

            const SizedBox(height: 8),

            // HELPFUL
            TextButton(
              onPressed: () async {
                final uid = _uid;
                if (uid == null) {
                  _showMessage('Silakan login terlebih dahulu.');
                  return;
                }
                try {
                  await _feedback.toggleHelpful(
                    mediaKey: widget.media.mediaKey,
                    reviewId: r.id,
                    uid: uid,
                  );
                } catch (e) {
                  _showMessage(
                    'Gagal memperbarui tanda Membantu: ${friendlyError(e)}',
                  );
                }
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  color: r.helpedByMe ? lightBlue : mutedText,
                  fontSize: 13,
                  fontWeight: r.helpedByMe ? FontWeight.w700 : FontWeight.w500,
                ),
                child: Text('Membantu (${r.helpful})'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}