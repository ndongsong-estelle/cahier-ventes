import 'package:sellam_now/core/api/api_client.dart';
import 'package:sellam_now/features/account/account_flow.dart';
import 'package:sellam_now/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => S.current = S.fr);

  test('message du serveur affiché seulement s’il porte un code métier', () {
    // Phrase écrite par Sellam (code présent) : affichée telle quelle.
    expect(
      messageFor(ApiException(status: 409, code: 'already_member', message: 'Cette personne fait déjà partie du magasin.')),
      'Cette personne fait déjà partie du magasin.',
    );
    // Messages bruts de Laravel (pas de code) : phrase générique, dans la langue de l'app.
    final raw404 = ApiException(status: 404, message: 'No query results for model [App\\Models\\Sale] 1');
    final raw422 = ApiException(status: 422, message: 'The phone field is required.');
    expect(messageFor(raw404), 'Un problème est survenu. Réessayez.');
    expect(messageFor(raw422), 'Un problème est survenu. Réessayez.');
    S.current = S.en;
    expect(messageFor(raw404), 'Something went wrong. Please try again.');
  });

  test('panne du serveur et absence de réseau : phrases dédiées', () {
    expect(messageFor(ApiException(status: 500, message: 'SQLSTATE[HY000]')), serverDownMessage);
    expect(messageFor(ApiException()), noNetworkMessage);
  });
}
