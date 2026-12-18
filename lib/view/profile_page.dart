import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/my_list_entry.dart';
import '../services/my_list_service.dart';
import '../services/user_service.dart';

import '../services/auth_service.dart';

import 'home_page.dart';
import 'media_detail_page.dart';
import '../models/media_model.dart';
import '../utils/labels.dart';
import 'ui_effects.dart';
import 'about_application_page.dart';
import 'settings_page.dart';
import 'my_list_history_page.dart';
import 'score_distribution_page.dart';
import 'profile/profile_theme.dart';
part 'profile/profile_models.dart';
part 'profile/profile_state_base.dart';
part 'profile/profile_header.dart';
part 'profile/profile_sidebar.dart';
part 'profile/profile_stats.dart';
part 'profile/profile_activity.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends _ProfileBase
    with
        _ProfileHeaderMixin,
        _ProfileSidebarMixin,
        _ProfileStatsMixin,
        _ProfileActivityMixin {
  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    _myListStream = _myListService.watchAll();
    _loadProfile();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MyListEntry>>(
      stream: _myListStream,
      builder: (context, snapshot) {
        if (snapshot.hasData) _entries = snapshot.data!;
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
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1200),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth >= 900;

                                final sidebar = Reveal(
                                  delay: const Duration(milliseconds: 120),
                                  child: _buildSidebar(context),
                                );
                                final main = Reveal(
                                  delay: const Duration(milliseconds: 200),
                                  child: _buildMainContent(context),
                                );

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Reveal(child: _buildHero(wide)),
                                    const SizedBox(height: 20),
                                    if (wide)
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(width: 320, child: sidebar),
                                          const SizedBox(width: 24),
                                          Expanded(child: main),
                                        ],
                                      )
                                    else ...[
                                      sidebar,
                                      const SizedBox(height: 24),
                                      main,
                                    ],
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
      },
    );
  }

  // ============================================================
  // MAIN CONTENT
  // ============================================================

  Widget _buildMainContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Statistik',
          'Semua Statistik Media',
          onTap: () => _openScoreDistribution(context),
        ),
        const SizedBox(height: 14),

        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _statisticsCard(title: 'Film', stats: _film),
              _statisticsCard(title: 'Series', stats: _series),
              _statisticsCard(title: 'J-Drama', stats: _jDrama),
              _statisticsCard(title: 'K-Drama', stats: _kDrama),
              _statisticsCard(title: 'Anime', stats: _anime),
            ];
            final columns = constraints.maxWidth >= 1100
                ? 5
                : constraints.maxWidth >= 650
                ? 3
                : 1;
            final spacing = 14.0;
            final itemWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (int i = 0; i < cards.length; i++)
                  SizedBox(
                    width: itemWidth,
                    child: Reveal(
                      delay: Duration(milliseconds: 300 + (i * 100)),
                      child: HoverLift(hoverScale: 1.015, child: cards[i]),
                    ),
                  ),
              ],
            );
          },
        ),

        const SizedBox(height: 32),

        _buildRecentActivity(context),
      ],
    );
  }
}