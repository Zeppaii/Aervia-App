import 'dart:convert';

enum BackendMode { demo, supabase }

class AppEnvironment {
  const AppEnvironment({this.url = '', this.publishableKey = ''});

  const AppEnvironment.fromBuild()
    : url = const String.fromEnvironment('SUPABASE_URL'),
      publishableKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  final String url;
  final String publishableKey;

  bool get _clientKey {
    if (publishableKey.startsWith('sb_publishable_')) return true;
    final parts = publishableKey.split('.');
    if (parts.length != 3 || parts.any((p) => p.isEmpty)) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'anon';
    } on FormatException {
      return false;
    }
  }

  BackendMode get mode {
    if (url.isEmpty && publishableKey.isEmpty) return BackendMode.demo;
    final uri = Uri.tryParse(url);
    final local = {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri?.host);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme != 'https' && !(local && uri.scheme == 'http')) ||
        !_clientKey) {
      throw const FormatException('Periksa URL dan publishable key Supabase.');
    }
    return BackendMode.supabase;
  }
}
