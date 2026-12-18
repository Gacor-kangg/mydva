import '../services/user_service.dart';

class UserRepository {
  final UserService _service;

  UserRepository({required this._service});

  String? get currentUid => _service.currentUid;

  Future<String> getCurrentUsername() => _service.getCurrentUsername();

  Future<Map<String, dynamic>> getCurrentProfile() =>
      _service.getCurrentProfile();

  Future<void> updateProfile({required String username, required String bio}) =>
      _service.updateProfile(username: username, bio: bio);
}
