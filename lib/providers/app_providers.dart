import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/models/github_repository.dart';
import 'package:nexus/services/community_service.dart';
import 'package:nexus/services/firebase_services.dart';
import 'package:nexus/services/github_repository_service.dart';

final firebaseReadyProvider = Provider<bool>((ref) => false);
final githubRepositoryServiceProvider = Provider<GitHubRepositoryService>(
  (ref) => GitHubRepositoryService(),
);
final githubRepositoriesProvider = FutureProvider<List<GitHubRepository>>(
  (ref) => ref.watch(githubRepositoryServiceProvider).fetchProjects(),
);
final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(ref.watch(firebaseReadyProvider)),
);
final communityServiceProvider = Provider<CommunityService>(
  (ref) => CommunityService(),
);
final callServiceProvider = Provider<CallService>((ref) => CallService());
final tabProvider = NotifierProvider<TabController, int>(TabController.new);

class TabController extends Notifier<int> {
  @override
  int build() => 0;
  void select(int value) => state = value;
}
