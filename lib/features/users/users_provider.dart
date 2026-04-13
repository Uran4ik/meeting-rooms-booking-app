import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../models/user.dart';

final usersProvider = FutureProvider<List<User>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get('/users');
  
  if (data is List) {
    return data.map((e) => User.fromJson(e as Map<String, dynamic>)).toList();
  }
  return [];
});