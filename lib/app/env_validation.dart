/// Shared by runtime bootstrap and the standalone release preflight.
void validateApiEnvironment({
  required String baseUrl,
  required bool production,
  required bool useMockApi,
  String? nativeFlavor,
}) {
  if (nativeFlavor != null && nativeFlavor != (production ? 'prod' : 'dev')) {
    throw const AppConfigurationException(
      'Entry point and native flavor do not match',
    );
  }
  final uri = Uri.tryParse(baseUrl);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const AppConfigurationException('Invalid API base URL');
  }
  if (production) {
    final host = uri.host.toLowerCase();
    if (uri.scheme != 'https' ||
        useMockApi ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == 'example.com' ||
        host == 'example.org' ||
        host == 'example.net' ||
        host.startsWith('example.') ||
        host.endsWith('.example.com') ||
        host.endsWith('.invalid')) {
      throw const AppConfigurationException(
        'Production requires a real HTTPS backend',
      );
    }
  }
}

/// Configuration failures are distinguishable from unreadable local data.
class AppConfigurationException extends FormatException {
  const AppConfigurationException(super.message);
}
