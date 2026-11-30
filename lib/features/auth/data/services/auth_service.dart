import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../profile/data/models/user_model.dart';
import '../../../profile/data/repositories/user_repository.dart';

class AuthService {
  final SupabaseClient? _injectedClient;
  final UserRepository _userRepository;

  AuthService({
    SupabaseClient? client,
    UserRepository? userRepository,
  })  : _injectedClient = client,
        _userRepository = userRepository ?? UserRepository(client: client);

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  Session? get currentSession => _client.auth.currentSession;

  User? get currentUser => _client.auth.currentUser;

  /// Queries `public.users` where `id_user = auth.currentUser!.id`.
  Future<UserModel?> fetchCurrentUserProfile() {
    return _userRepository.fetchCurrentProfile();
  }

  /// Clears the active Supabase session.
  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
