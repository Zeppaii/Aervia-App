enum BackendMode { demo, supabase }

class AppEnvironment {
  const AppEnvironment({this.url = '', this.publishableKey = ''});

  const AppEnvironment.fromBuild()
    : url = const String.fromEnvironment('SUPABASE_URL'),
      publishableKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  final String url;
  final String publishableKey;

  BackendMode get mode {
    if (url.isEmpty && publishableKey.isEmpty) return BackendMode.demo;
    final uri = Uri.tryParse(url);
    final local = {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri?.host);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'https' && !(local && uri.scheme == 'http')) ||
        !publishableKey.startsWith('sb_publishable_')) {
      throw const FormatException('Periksa URL dan publishable key Supabase.');
    }
    return BackendMode.supabase;
  }
}
