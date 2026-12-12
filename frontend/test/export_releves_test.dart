// Export CSV des relevés depuis le profil administrateur.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:comparateur_prix_app/models/user.dart';
import 'package:comparateur_prix_app/screens/profil_screen.dart';
import 'package:comparateur_prix_app/services/export_service.dart';
import 'package:comparateur_prix_app/services/session.dart';

import 'helpers/helpers.dart';

const _csv = '﻿Date;Produit;Marché;Prix (Ar);Unité;Contributeur;Statut\n'
    '2026-12-10;Riz;Bazar Be;2 800,00;kg;Rado;valide\n';

http.Response _json(Object corps, [int statut = 200]) => http.Response(
  jsonEncode(corps),
  statut,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Faux serveur : CSV (ou erreur) sur l'export, liste vide ailleurs.
MockClient _serveur(List<http.Request> requetes, {int statutExport = 200}) {
  return MockClient((requete) async {
    requetes.add(requete);
    if (requete.url.path.endsWith('/releves/export')) {
      if (statutExport != 200) {
        return _json({'message': 'Accès réservé aux administrateurs.'},
            statutExport);
      }
      return http.Response.bytes(utf8.encode(_csv), 200,
          headers: {'content-type': 'text/csv; charset=UTF-8'});
    }
    return _json({'data': [], 'meta': {'total': 0}});
  });
}

Future<void> _connecter(String role) => Session.instance.connecter(
  'jeton-test',
  User(id: 1, name: 'Test', email: 'test@exemple.mg', role: role),
);

void main() {
  late List<({Uint8List octets, String nom})> remis;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    remis = [];
    ExportService.remettre =
        (octets, nom) async => remis.add((octets: octets, nom: nom));
  });

  test('le nom du fichier est horodaté', () {
    expect(
      ExportService.nomFichier(DateTime(2026, 3, 5, 8, 7)),
      'releves_prix_2026-03-05_0807.csv',
    );
  });

  test('télécharge le CSV avec le jeton et le remet tel quel', () async {
    await _connecter('admin');
    final requetes = <http.Request>[];

    final nom = await http.runWithClient(
      () => ExportService.exporterReleves(maintenant: DateTime(2026, 12, 12)),
      () => _serveur(requetes),
    );

    expect(nom, 'releves_prix_2026-12-12_0000.csv');
    expect(requetes.single.url.path, endsWith('/releves/export'));
    expect(requetes.single.headers['Authorization'], 'Bearer jeton-test');
    expect(remis.single.octets, utf8.encode(_csv));
  });

  testWidgets('le bouton n’apparaît pas pour un contributeur', (tester) async {
    await _connecter('contributeur');
    await http.runWithClient(() async {
      await tester.pumpApp(const ProfilScreen(), disableAnimations: true);
      await tester.pumpAndSettle();
    }, () => _serveur([]));

    expect(find.text('Exporter les relevés (CSV)'), findsNothing);
  });

  testWidgets('l’admin exporte les relevés depuis son profil', (tester) async {
    await _connecter('admin');
    final requetes = <http.Request>[];

    await http.runWithClient(() async {
      await tester.pumpApp(const ProfilScreen(), disableAnimations: true);
      await tester.pumpAndSettle();

      final bouton = find.text('Exporter les relevés (CSV)');
      await tester.scrollUntilVisible(bouton, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(bouton);
      await tester.pumpAndSettle();
      await tester.tap(bouton);
      await tester.pumpAndSettle();
    }, () => _serveur(requetes));

    expect(remis, hasLength(1));
    expect(remis.single.octets, utf8.encode(_csv));
    expect(find.textContaining('Export prêt'), findsOneWidget);
  });

  testWidgets('un refus du serveur est expliqué sans rien partager', (
    tester,
  ) async {
    await _connecter('admin');

    await http.runWithClient(() async {
      await tester.pumpApp(const ProfilScreen(), disableAnimations: true);
      await tester.pumpAndSettle();

      final bouton = find.text('Exporter les relevés (CSV)');
      await tester.scrollUntilVisible(bouton, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(bouton);
      await tester.pumpAndSettle();
      await tester.tap(bouton);
      await tester.pumpAndSettle();
    }, () => _serveur([], statutExport: 403));

    expect(remis, isEmpty);
    expect(
      find.text('Export impossible : Accès réservé aux administrateurs.'),
      findsOneWidget,
    );
  });
}
