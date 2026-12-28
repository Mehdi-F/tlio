import '../firebase_options.dart';

class GoogleBooksConfig {
  static const baseUrl = 'https://www.googleapis.com/books/v1';

  static const _fromBuild = String.fromEnvironment('GOOGLE_BOOKS_API_KEY');

  /// The key given to the build, or the Firebase project's own, for which the
  /// Books API is enabled too. Never none: Google refuses anonymous requests
  /// (429).
  static String get apiKey => _fromBuild.isNotEmpty ? _fromBuild : DefaultFirebaseOptions.currentPlatform.apiKey;
}
