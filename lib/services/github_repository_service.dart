import 'dart:async';

import 'package:dio/dio.dart';
import 'package:nexus/models/github_repository.dart';

class GitHubRepositoryService {
  GitHubRepositoryService()
    : _dio = Dio(
        BaseOptions(
          baseUrl: 'https://api.github.com',
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
          },
        ),
      );

  final Dio _dio;

  Future<List<GitHubRepository>> fetchProjects() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/search/repositories',
        queryParameters: {
          'q': 'topic:gamedev OR topic:flutter OR topic:open-source-game',
          'sort': 'stars',
          'order': 'desc',
          'per_page': 5,
        },
      );
      final items = response.data?['items'];
      if (items is! List) {
        throw const FormatException('GitHub returned an invalid project list.');
      }
      return items
          .map(
            (item) => GitHubRepository.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(growable: false);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        throw TimeoutException('GitHub did not respond in time.');
      }
      if (error.type == DioExceptionType.connectionError) {
        throw const GitHubOfflineException();
      }
      if (error.response?.statusCode == 403 ||
          error.response?.statusCode == 429) {
        throw const GitHubRateLimitException();
      }
      rethrow;
    }
  }
}

class GitHubOfflineException implements Exception {
  const GitHubOfflineException();
}

class GitHubRateLimitException implements Exception {
  const GitHubRateLimitException();
}
