import 'dart:convert';
import 'dart:io';

import 'package:aervia/features/auth/data/session_sources.dart';
import 'package:aervia/features/auth/domain/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _VerifierStore extends GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }
}

void main() {
  test('official client uses PKCE email redirects, confirmation status and password session', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final calls = <({Uri uri, Map<String, dynamic> body})>[];
    final user = {
      'id': 'fixture',
      'aud': 'authenticated',
      'email': 'test@example.test',
      'user_metadata': {'full_name': 'Rani'},
    };
    server.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      calls.add((
        uri: req.uri,
        body: text.isEmpty ? {} : jsonDecode(text) as Map<String, dynamic>,
      ));
      final expired = calls.last.body['token'] == '000000';
      final invalid = calls.last.body['password'] == 'wrong';
      if (expired || invalid) {
        req.response.statusCode = 400;
        req.response.headers.contentType = ContentType.json;
        req.response.headers.set('X-Supabase-Api-Version', '2024-01-01');
        req.response.write(
          jsonEncode({
            'code': expired ? 'otp_expired' : 'invalid_credentials',
            'message': 'Fixture rejection',
          }),
        );
        await req.response.close();
        return;
      }
      final response = switch (req.uri.path) {
        '/signup' || '/user' => user,
        '/token' || '/verify' => {
          'access_token': 'fixture-token',
          'refresh_token': 'fixture-refresh',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': user,
        },
        _ => <String, dynamic>{},
      };
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(response));
      await req.response.close();
    });
    final sdk = GoTrueClient(
      url: 'http://127.0.0.1:${server.port}',
      autoRefreshToken: false,
      asyncStorage: _VerifierStore(),
    );
    addTearDown(sdk.dispose);
    final repo = SupabaseSession(sdk);
    expect(
      await repo.register('Rani', 'test@example.test', 'fixture-pass'),
      isTrue,
    );
    expect(calls.last.body['data'], {'full_name': 'Rani'});
    expect(
      calls.last.uri.queryParameters['redirect_to'],
      SupabaseSession.callback,
    );
    await repo.requestReset('test@example.test');
    expect(calls.last.uri.path, '/recover');
    expect(calls.last.body['code_challenge'], isNotEmpty);
    expect(
      calls.last.uri.queryParameters['redirect_to'],
      SupabaseSession.callback,
    );
    await expectLater(
      repo.signIn('test@example.test', 'wrong'),
      throwsA(isA<AccountFailure>()),
    );
    await expectLater(repo.startGoogle(), throwsA(isA<AccountFailure>()));
    final oauth = await sdk.getOAuthSignInUrl(
      provider: OAuthProvider.google,
      redirectTo: SupabaseSession.callback,
      queryParams: {'prompt': 'select_account'},
    );
    final url = Uri.parse(oauth.url);
    expect(url.queryParameters['provider'], 'google');
    expect(url.queryParameters['code_challenge'], isNotEmpty);
    expect(url.queryParameters['prompt'], 'select_account');
    await sdk.getSessionFromUrl(
      Uri.parse('${SupabaseSession.callback}?code=fixture-code'),
    );
    expect(calls.last.uri.queryParameters['grant_type'], 'pkce');
    expect(calls.last.body['code_verifier'], isNotEmpty);
    expect(repo.current, AccessState.signedIn);
    await repo.signOut();
    expect(repo.current, AccessState.signedOut);
    await repo.signIn('test@example.test', 'fixture-pass');
    expect(calls.last.uri.queryParameters['grant_type'], 'password');
    expect(repo.current, AccessState.signedIn);
    expect(repo.displayName, 'Rani');
    await repo.changePassword('fixture-replacement');
    expect(calls.last.uri.path, '/user');
    final restored = GoTrueClient(
      url: 'http://127.0.0.1:${server.port}',
      autoRefreshToken: false,
      asyncStorage: _VerifierStore(),
    );
    addTearDown(restored.dispose);
    await restored.recoverSession(jsonEncode(sdk.currentSession!.toJson()));
    expect(SupabaseSession(restored).userId, repo.userId);
    await restored.signOut();
    expect(SupabaseSession(restored).current, AccessState.signedOut);
    await repo.requestPhoneCode('+628123456789');
    expect(calls.last.uri.path, '/otp');
    expect(calls.last.body['create_user'], false);
    await repo.requestPhoneCode('+628123456789', registrationName: 'Rani');
    expect(calls.last.body['create_user'], true);
    expect(calls.last.body['data'], {'full_name': 'Rani'});
    await expectLater(
      repo.verifyPhoneCode('+628123456789', '000000'),
      throwsA(isA<AccountFailure>()),
    );
    await repo.verifyPhoneCode('+628123456789', '123456');
    expect(calls.last.uri.path, '/verify');
    expect(calls.last.body['type'], 'sms');
    expect(calls.last.body['phone'], '+628123456789');
    expect(calls.last.body['token'], '123456');
    final expired = Map<String, dynamic>.from(sdk.currentSession!.toJson());
    final payload = base64Url
        .encode(utf8.encode(jsonEncode({'sub': 'fixture', 'exp': 1})))
        .replaceAll('=', '');
    expired['access_token'] = 'eyJhbGciOiJIUzI1NiJ9.$payload.Zml4dHVyZQ';
    final subscription = restored.onAuthStateChange.listen(
      (_) {},
      onError: (Object _) {},
    );
    addTearDown(subscription.cancel);
    await expectLater(
      restored.recoverSession(jsonEncode(expired)),
      throwsA(isA<AuthException>()),
    );
    expect(SupabaseSession(restored).current, AccessState.signedOut);
  });
}
