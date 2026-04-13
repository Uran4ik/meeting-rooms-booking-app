import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user.dart';
import 'api_client.dart';
import 'providers.dart';

final currentUserProvider = FutureProvider<User?>((ref) async {
  final api = ref.read(apiClientProvider);
  try {
    final data = await api.get('/auth/me');
    return User.fromJson(data);
  } catch (e) {
    return null;
  }
});

Future<void> updateProfile(WidgetRef ref, String name) async {
  final api = ref.read(apiClientProvider);
  
  try {
    await api.put('/auth/profile', {'name': name});
    ref.invalidate(currentUserProvider);
  } catch (e) {
    rethrow;
  }
}