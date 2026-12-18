part of '../profile_page.dart';

/// Header profil, tombol menu, dan bagian hero (avatar dan angka ringkas).
mixin _ProfileHeaderMixin on _ProfileBase {
  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: headerColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          // BACK TO HOMEPAGE
          _headerButton(
            text: 'Kembali',
            color: Colors.white,
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const HomePage()),
              );
            },
          ),

          const SizedBox(width: 6),

          const Text(
            'PROFIL',
            style: TextStyle(
              color: mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ),
          ),

          const Spacer(),

          // MENU 3 GARIS (About, Settings, Logout)
          PopupMenuButton<String>(
            tooltip: '',
            offset: const Offset(0, 48),
            color: cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: borderColor),
            ),
            onSelected: (value) async {
              if (value == 'about') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AboutApplicationPage(),
                  ),
                );
              } else if (value == 'settings') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
                if (mounted) await _loadProfile();
              } else if (value == 'logout') {
                _showLogoutDialog(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'about',
                child: Text(
                  'Tentang Aplikasi',
                  style: TextStyle(color: lightBlue, fontSize: 14),
                ),
              ),
              PopupMenuItem<String>(
                value: 'settings',
                child: Text(
                  'Pengaturan',
                  style: TextStyle(color: lightBlue, fontSize: 14),
                ),
              ),
              PopupMenuItem<String>(
                value: 'logout',
                child: Text(
                  'Logout',
                  style: TextStyle(color: Color(0xFFE57373), fontSize: 14),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  3,
                  (i) => Container(
                    width: 22,
                    height: 2,
                    margin: EdgeInsets.only(top: i == 0 ? 0 : 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerButton({
    required String text,
    required VoidCallback onPressed,
    Color color = lightBlue,
  }) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ============================================================
  // LOGOUT DIALOG
  // ============================================================

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Logout'),
          content: const Text('Apakah Anda yakin ingin logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await AuthService().signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).popUntil((route) => route.isFirst);
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Gagal logout. Silakan coba lagi.'),
                    ),
                  );
                }
              },
              child: const Text('Logout', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // HERO (foto + nama + ringkasan angka)
  // ============================================================

  Widget _buildHero(bool wide) {
    final all = _film + _series + _anime + _jDrama + _kDrama;

    final avatar = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child:
          (_profile['photoUrl'] ?? _user?.photoURL) is String &&
              ((_profile['photoUrl'] ?? _user?.photoURL) as String).isNotEmpty
          ? CachedNetworkImage(
              imageUrl: (_profile['photoUrl'] ?? _user!.photoURL!) as String,
              width: 120,
              height: 120,
              fit: BoxFit.cover,
              fadeInDuration: const Duration(milliseconds: 350),
              placeholder: (context, url) => _avatarFallback(),
              errorWidget: (context, url, error) => _avatarFallback(),
            )
          : _avatarFallback(),
    );

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _loadingProfile ? 'Memuat profil...' : _username,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Anggota sejak ${_joinedDate()}',
          style: TextStyle(color: mutedText, fontSize: 14),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x223FA35B),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x663FA35B)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              const Text(
                'Online',
                style: TextStyle(
                  color: Color(0xFF7FD69A),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final numbers = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _heroNumber('Total', all.total),
        const SizedBox(width: 28),
        _heroNumber('Selesai', all.completed),
        const SizedBox(width: 28),
        _heroNumber('Direncanakan', all.planToWatch),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D2B4A), Color(0xFF151516)],
        ),
      ),
      child: wide
          ? Row(
              children: [
                avatar,
                const SizedBox(width: 24),
                identity,
                const Spacer(),
                numbers,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    avatar,
                    const SizedBox(width: 18),
                    Flexible(child: identity),
                  ],
                ),
                const SizedBox(height: 20),
                numbers,
              ],
            ),
    );
  }

  Widget _avatarFallback() => Container(
    width: 120,
    height: 120,
    color: cardColor,
    alignment: Alignment.center,
    child: Text(
      _username.isEmpty ? 'U' : _username[0].toUpperCase(),
      style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold),
    ),
  );

  Widget _heroNumber(String label, int value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value.toString(),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: mutedText,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}
