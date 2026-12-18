part of '../home_page.dart';

/// Header home: logo, pencarian, dan tombol profil.
mixin _HomeHeaderMixin on _HomeBase {
  // ============================================================
  // HEADER / NAVBAR
  // ============================================================

  Widget _buildHeader() {
    final wide = MediaQuery.of(context).size.width >= 720;

    return ValueListenableBuilder<double>(
      valueListenable: _headerOpacity,
      builder: (context, t, _) {
        // Transparan di atas hero, makin solid saat di-scroll.
        final bgAlpha = 0.35 + 0.57 * t;
        final borderAlpha = t;

        return ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Material(
              color: headerColor.withAlpha((bgAlpha * 255).round()),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: borderColor.withAlpha((borderAlpha * 255).round()),
                    ),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: _headerHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          // LOGO (klik = kembali ke atas)
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: _scrollToTop,
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(5),
                                    child: Image.asset(
                                      'assets/logo.png',
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  if (wide) ...[
                                    const SizedBox(width: 10),
                                    const Text(
                                      'MYDVA',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(width: 16),

                          // TOMBOL SEARCH
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _buildSearchButton(wide),
                            ),
                          ),

                          const SizedBox(width: 12),

                          _buildProfileButton(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchButton(bool wide) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: AppColors.card,
          shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            hoverColor: const Color(0x144A6FC3),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SearchPage(repository: _repository),
                ),
              );
            },
            child: Container(
              height: 40,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                wide ? 'Cari film, series, anime...' : 'Cari judul...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PROFILE BUTTON
  // ============================================================

  Widget _buildProfileButton() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ProfilePage()),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF444444)),
          ),
          child: StreamBuilder<String?>(
            stream: _photoStream,
            builder: (context, snapshot) {
              // Foto profil belum datang -> shimmer
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const ProfileAvatarSkeleton(radius: 18);
              }
              final photoUrl = snapshot.data;
              final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
              return CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF26262A),
                // Bila user belum punya foto (atau foto gagal dimuat),
                // tampilkan ikon orang sebagai gambar bawaan.
                backgroundImage: hasPhoto
                    ? CachedNetworkImageProvider(photoUrl)
                    : null,
                onBackgroundImageError: hasPhoto ? (_, __) {} : null,
                child: hasPhoto
                    ? null
                    : const Icon(
                        Icons.person,
                        size: 20,
                        color: Color(0xFF8E8E93),
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}
