part of '../profile_page.dart';

// ============================================================
// DATA CLASS STATISTIK
// ============================================================

class _Stats {
  final int watching;
  final int completed;
  final int onHold;
  final int dropped;
  final int planToWatch;

  const _Stats({
    required this.watching,
    required this.completed,
    required this.onHold,
    required this.dropped,
    required this.planToWatch,
  });

  int get total => watching + completed + onHold + dropped + planToWatch;

  _Stats operator +(_Stats o) => _Stats(
    watching: watching + o.watching,
    completed: completed + o.completed,
    onHold: onHold + o.onHold,
    dropped: dropped + o.dropped,
    planToWatch: planToWatch + o.planToWatch,
  );
}
