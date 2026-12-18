import 'dart:async';

import '../services/api_cache.dart';
import '../utils/error_message.dart';

import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

import 'app_colors.dart';
import 'media_detail_page.dart';
import 'media_listpage.dart';
import 'no_internet_view.dart';
import '../models/media_model.dart';
import '../models/media_season.dart';
import '../repositories/media_repository.dart';
import '../services/anilist_service.dart';
import '../services/kitsu_service.dart';
import '../services/tmdb_service.dart';
import '../services/user_service.dart';
import 'poster_image.dart';
import 'profile_page.dart';
import 'search_page.dart';
import 'skeletons.dart';
import 'ui_effects.dart';
import 'home/home_theme.dart';

part 'home/home_models.dart';
part 'home/home_widgets.dart';
part 'home/home_state_base.dart';
part 'home/home_hero.dart';
part 'home/home_data.dart';
part 'home/home_header.dart';
part 'home/home_sections.dart';

const double _headerHeight = 62;

const int _popularLimit = 15;

const int _newestLimit = 12;

const int _heroCount = 5;

const Duration _heroInterval = Duration(seconds: 6);

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends _HomeBase
    with _HeroMixin, _HomeDataMixin, _HomeHeaderMixin, _HomeSectionsMixin {
  @override
  void initState() {
    super.initState();
    _tmdbService = TmdbService();
    _anilistService = AnilistService();
    _kitsuService = KitsuService();
    _repository = MediaRepository(
      tmdbService: _tmdbService,
      anilistService: _anilistService,
      kitsuService: _kitsuService,
    );
    _scrollController.addListener(_onScroll);
    _connectionSub = InternetConnection().onStatusChange.listen(
      _onConnectionChanged,
    );
    _loadHomeData();
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    _heroTimer?.cancel();
    _heroController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _headerOpacity.dispose();
    _repository.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted) return;
    if (_scrollController.hasClients) {
      _headerOpacity.value = (_scrollController.offset / 140).clamp(0.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_offline) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: NoInternetView(
          isRetrying: _isLoading,
          onRetry: () => _loadHomeData(userInitiated: true),
        ),
      );
    }

    final sections = _buildSections();
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(bottom: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_heroItems.isNotEmpty) _buildHero(),
                if (_heroItems.isEmpty && _isLoading)
                  HeroSkeleton(
                    topInset: _headerTotal(),
                    wide: MediaQuery.of(context).size.width >= 720,
                  ),
                const SizedBox(height: 26),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final section in sections) ...[
                          KeyedSubtree(
                            key: _keyFor(section.title),
                            child: _buildSectionTitle(section),
                          ),
                          const SizedBox(height: 12),
                          _buildHorizontalList(section),
                          const SizedBox(height: 28),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: _buildHeader()),
        ],
      ),
    );
  }
}