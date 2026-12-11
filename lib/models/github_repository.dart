class GitHubRepository {
  const GitHubRepository({
    required this.name,
    required this.fullName,
    required this.description,
    required this.url,
    required this.stars,
    required this.language,
  });

  final String name;
  final String fullName;
  final String description;
  final String url;
  final int stars;
  final String? language;

  factory GitHubRepository.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final fullName = json['full_name'];
    final url = json['html_url'];
    final stars = json['stargazers_count'];
    final description = json['description'];
    final language = json['language'];
    if (name is! String ||
        fullName is! String ||
        url is! String ||
        stars is! int ||
        (description != null && description is! String) ||
        (language != null && language is! String)) {
      throw const FormatException('GitHub returned an invalid repository.');
    }
    return GitHubRepository(
      name: name,
      fullName: fullName,
      description: description as String? ?? '',
      url: url,
      stars: stars,
      language: language as String?,
    );
  }
}
