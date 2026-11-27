import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInService {
  GoogleSignInService._();

  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const ['email'],
    serverClientId: _serverClientId == '' ? null : _serverClientId,
  );

  static Future<GoogleSignInAccount?> signIn() async {
    final account = await _googleSignIn.signIn();
    if (account == null) return null;
    final authentication = await account.authentication;
    if (authentication.idToken == null || authentication.idToken!.isEmpty) {
      throw StateError(
        'Google no devolvió una credencial válida. Revisa la configuración OAuth de Android.',
      );
    }
    return account;
  }
}
