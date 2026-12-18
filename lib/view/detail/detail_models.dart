part of '../media_detail_page.dart';

class _Review {
  final String id, uid, user, text;
  final int? score;
  final DateTime date;
  final bool spoiler;
  final int helpful;
  final bool helpedByMe;
  _Review({
    required this.id,
    required this.uid,
    required this.user,
    required this.text,
    required this.score,
    required this.date,
    required this.spoiler,
    required this.helpful,
    required this.helpedByMe,
  });
}

class _Comment {
  final String id, uid, user, text;
  final DateTime date;
  final String? parentDiscussionId;

  _Comment({
    required this.id,
    required this.uid,
    required this.user,
    required this.text,
    required this.date,
    this.parentDiscussionId,
  });
}

// ============================================================
// HALAMAN DETAIL
// ============================================================
