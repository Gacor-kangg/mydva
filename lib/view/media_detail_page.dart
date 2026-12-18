import 'dart:async';

import '../utils/error_message.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_view/photo_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'trailer_player.dart';

import '../controllers/media_feedback_controller.dart';
import '../controllers/media_detail_controller.dart';
import '../models/media_detail_model.dart';
import '../repositories/media_feedback_repository.dart';
import '../services/media_feedback_service.dart';

import '../controllers/my_list_controller.dart';
import '../models/media_model.dart';
import '../repositories/my_list_repository.dart';
import '../repositories/user_repository.dart';
import '../services/my_list_service.dart';
import '../services/user_service.dart';
import '../utils/labels.dart';
import '../services/moderation_service.dart';
import 'report_dialog.dart';
import 'poster_image.dart';
import 'ui_effects.dart';
import 'detail/detail_theme.dart';

part 'detail/detail_models.dart';
part 'detail/detail_state_base.dart';
part 'detail/my_list_actions.dart';
part 'detail/hero_section.dart';
part 'detail/overview_section.dart';
part 'detail/feedback_common.dart';
part 'detail/reviews_section.dart';
part 'detail/discussion_section.dart';
part 'detail/detail_widgets.dart';

const List<String> _statuses = [
  'Watching',
  'Completed',
  'On-Hold',
  'Dropped',
  'Plan to Watch',
];

const List<String> _tabLabels = ['Ringkasan', 'Pemeran', 'Review', 'Diskusi'];

class MediaDetailPage extends StatefulWidget {
  final MediaModel media;

  const MediaDetailPage({super.key, required this.media});

  @override
  State<MediaDetailPage> createState() => _MediaDetailPageState();
}

class _MediaDetailPageState extends _DetailStateBase
    with
        _MyListMixin,
        _HeroMixin,
        _OverviewMixin,
        _FeedbackCommonMixin,
        _ReviewsMixin,
        _DiscussionMixin {
  @override
  void initState() {
    super.initState();

    _progressFocus.addListener(_handleProgressFocus);

    _loadApiDetail();
    _loadMyList();
    _loadUsername();
    _listenModeration();
  }

  void _listenModeration() {
    _blockedSub = _moderation.blockedUids().listen((ids) {
      if (mounted) setState(() => _blockedUids = ids);
    }, onError: (_) {});
    _hiddenSub = _moderation.hiddenIds().listen((ids) {
      if (mounted) setState(() => _hiddenIds = ids);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _blockedSub?.cancel();
    _hiddenSub?.cancel();
    _progressFocus.removeListener(_handleProgressFocus);

    _reviewController.dispose();
    _commentController.dispose();
    _replyController.dispose();
    _detailController.dispose();
    _progressController.dispose();
    _progressFocus.dispose();

    super.dispose();
  }

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 800;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Reveal(child: _buildHero(wide)),
                                const SizedBox(height: 24),
                                Reveal(
                                  delay: const Duration(milliseconds: 120),
                                  child: _buildTabBar(),
                                ),
                                const SizedBox(height: 18),
                                Reveal(
                                  delay: const Duration(milliseconds: 200),
                                  child: _buildTabContent(wide),
                                ),
                                const SizedBox(height: 40),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // TAB BAR
  // ----------------------------------------------------------

  Widget _buildTabBar() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [for (int i = 0; i < _tabLabels.length; i++) _tabItem(i)],
        ),
      ),
    );
  }

  Widget _tabItem(int index) {
    final selected = _tab == index;

    String label = _tabLabels[index];

    return InkWell(
      onTap: () => setState(() => _tab = index),
      hoverColor: const Color(0x114A6FC3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? lightBlue : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            color: selected ? Colors.white : mutedText,
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
          child: Text(label),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // TAB CONTENT (berganti dengan fade)
  // ----------------------------------------------------------

  Widget _buildTabContent(bool wide) {
    final Widget content;

    switch (_tab) {
      case 0:
        content = _buildOverview(wide);
        break;
      case 1:
        content = _buildCast();
        break;
      case 2:
        content = _buildReviews();
        break;
      default:
        content = _buildDiscussion();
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
        key: ValueKey(_tab),
        width: double.infinity,
        child: content,
      ),
    );
  }
}