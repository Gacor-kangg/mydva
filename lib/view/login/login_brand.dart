part of '../login_page.dart';

/// Panel merek di sisi kiri (judul dan angka ringkas).
mixin _LoginBrandMixin on _LoginBase, _LoginWallMixin {
  // ============================================================
  // PANEL KIRI: DINDING POSTER + NAMA APLIKASI (layar lebar)
  // ============================================================

  Widget _buildBrandPanel() {
    return Container(
      color: const Color(0xFF101114),
      child: Stack(
        children: [
          Positioned.fill(child: _buildPosterWall()),

          // Gelapkan poster supaya teks mudah dibaca
          Positioned.fill(child: Container(color: const Color(0x990B0B0C))),

          // Gradasi di bagian bawah untuk teks
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 320,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000B0B0C), Color(0xF20B0B0C)],
                ),
              ),
            ),
          ),

          // Logo
          Positioned(
            top: 26,
            left: 30,
            child: Reveal(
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
              ),
            ),
          ),

          // Tagline + jumlah judul
          Positioned(
            left: 30,
            right: 30,
            bottom: 34,
            child: Reveal(
              delay: const Duration(milliseconds: 250),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Catat, nilai, dan diskusikan film, series, dan anime.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _countItem(_movieCount, 'Film'),
                      const SizedBox(width: 28),
                      _countItem(_seriesCount, 'Series'),
                      const SizedBox(width: 28),
                      _countItem(_animeCount, 'Anime'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countItem(int count, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: AppColors.mutedText,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}
