import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/models/github_repository.dart';

void main() {
  test('GitHub repository model parses a public repository response', () {
    final repository = GitHubRepository.fromJson({
      'name': 'engine',
      'full_name': 'studio/engine',
      'description': 'A real-time game engine.',
      'html_url': 'https://github.com/studio/engine',
      'stargazers_count': 1234,
      'language': 'Dart',
    });

    expect(repository.fullName, 'studio/engine');
    expect(repository.stars, 1234);
    expect(repository.language, 'Dart');
  });

  test('GitHub repository parser rejects malformed response data', () {
    expect(() => GitHubRepository.fromJson(const {}), throwsFormatException);
  });
}
