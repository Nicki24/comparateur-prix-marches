// Catégories du formulaire produit : liste déroulante facultative.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:comparateur_prix_app/screens/admin_gestion_screen.dart';

import 'helpers/helpers.dart';

http.Response _json(Object corps, [int statut = 200]) => http.Response(
  jsonEncode(corps),
  statut,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('le formulaire produit propose les catégories existantes', (
    tester,
  ) async {
    final client = MockClient((requete) async => _json({'data': []}));

    await http.runWithClient(() async {
      await tester.pumpApp(
        const AdminGestionScreen(type: AdminGestionType.produits),
        disableAnimations: true,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Ajouter un produit'));
      await tester.pumpAndSettle();

      expect(find.text('Catégorie (facultatif)'), findsOneWidget);
      expect(find.text('Aucune'), findsOneWidget);

      await tester.tap(find.text('Aucune'));
      await tester.pumpAndSettle();

      for (final categorie in const [
        'Céréales',
        'Fruits & légumes',
        'Légumineuses',
        'Produits de base',
        'Produits laitiers',
      ]) {
        expect(find.text(categorie), findsOneWidget);
      }

      await tester.tap(find.text('Céréales'));
      await tester.pumpAndSettle();
      expect(find.text('Céréales'), findsOneWidget);
    }, () => client);
  });
}
