// Préremplissage du formulaire quand on part d'un relevé existant.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:comparateur_prix_app/models/marche.dart';
import 'package:comparateur_prix_app/models/produit.dart';
import 'package:comparateur_prix_app/screens/saisie_releve_screen.dart';
import 'package:comparateur_prix_app/theme/app_theme.dart';

http.Response _json(Object corps) => http.Response(
      jsonEncode(corps),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const _produit = Produit(
  id: 1,
  nom: 'Riz local',
  uniteMesure: 'kg',
  categorie: 'Céréales',
  actif: true,
);

const _marche = Marche(
  id: 2,
  nom: 'Marché Sakama',
  localisation: 'Toliara',
  quartier: 'Sakama',
  actif: true,
);

MockClient _client() {
  return MockClient((requete) async {
    final chemin = requete.url.path;
    if (chemin.endsWith('/produits')) {
      return _json({
        'data': [
          {
            'id': 1,
            'nom': 'Riz local',
            'unite_mesure': 'kg',
            'categorie': 'Céréales',
            'actif': true,
          },
        ],
      });
    }
    if (chemin.endsWith('/marches')) {
      return _json({
        'data': [
          {
            'id': 2,
            'nom': 'Marché Sakama',
            'localisation': 'Toliara',
            'quartier': 'Sakama',
            'actif': true,
          },
        ],
      });
    }
    return _json({'data': []});
  });
}

class _Ouverture extends StatelessWidget {
  const _Ouverture();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SaisieReleveScreen(
                produitInitial: _produit,
                marcheInitial: _marche,
                valeurInitiale: 3200,
              ),
            ),
          ),
          child: const Text('Ouvrir le formulaire'),
        ),
      ),
    );
  }
}

void main() async {
  await initializeDateFormatting('fr_FR');

  testWidgets('le formulaire reprend le produit, le marché et le prix', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const _Ouverture()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ouvrir le formulaire'));
      await tester.pumpAndSettle();

      final champPrix = tester.widget<TextFormField>(
        find.byType(TextFormField),
      );
      expect(champPrix.controller?.text, '3200');
      expect(find.text('Riz local'), findsWidgets);
      expect(find.text('Marché Sakama'), findsWidgets);
    }, _client);
  });

  testWidgets('un formulaire prérempli n’est pas considéré comme modifié', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const _Ouverture()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ouvrir le formulaire'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Modifications non enregistrées'), findsNothing);
      expect(find.text('Ouvrir le formulaire'), findsOneWidget);
    }, _client);
  });
}
