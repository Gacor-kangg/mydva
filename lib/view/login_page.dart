import 'package:material_ui/material_ui.dart';

import '../controllers/auth_controller.dart';
import '../repositories/auth_repository.dart';
import '../services/auth_service.dart';

import 'about_application_page.dart';
import 'app_colors.dart';
import '../models/media_model.dart';
import 'poster_image.dart';
import 'ui_effects.dart';
import '../repositories/media_repository.dart';
import '../services/tmdb_service.dart';
import '../services/anilist_service.dart';
import '../services/kitsu_service.dart';

part 'login/login_models.dart';
part 'login/login_widgets.dart';
part 'login/login_state_base.dart';
part 'login/login_auth.dart';
part 'login/login_wall.dart';
part 'login/login_brand.dart';
part 'login/login_forms.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends _LoginBase
    with _LoginAuthMixin, _LoginWallMixin, _LoginBrandMixin, _LoginFormMixin {
  @override
  void initState() {
    super.initState();

    _wallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 80),
    )..repeat();

    _authController = AuthController(
      repository: AuthRepository(service: AuthService()),
    );

    _mediaRepository = MediaRepository(
      tmdbService: TmdbService(),
      anilistService: AnilistService(),
      kitsuService: KitsuService(),
    );

    _loadWallPosters();
  }

  @override
  void dispose() {
    _wallController.dispose();
    _mediaRepository.dispose();

    _loginId.dispose();
    _loginPass.dispose();
    _regUser.dispose();
    _regEmail.dispose();
    _regPass.dispose();
    _regConfirm.dispose();
    _forgotEmail.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;

          if (wide) {
            return Row(
              children: [
                Expanded(flex: 11, child: _buildBrandPanel()),
                Expanded(flex: 10, child: _buildFormPanel(wide: true)),
              ],
            );
          }

          return Stack(
            children: [
              Positioned.fill(child: _buildBackdrop()),
              _buildFormPanel(wide: false),
            ],
          );
        },
      ),
    );
  }
}