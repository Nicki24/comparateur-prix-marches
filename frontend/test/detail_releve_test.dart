// Fiche détaillée d'un relevé : informations affichées, statut et actions.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:comparateur_prix_app/models/marche.dart';
import 'package:comparateur_prix_app/models/produit.dart';
import 'package:comparateur_prix_app/models/releve_prix.dart';
import 'package:comparateur_prix_app/theme/app_theme.dart';
import 'package:comparateur_prix_app/utils/formats.dart';
import 'package:comparateur_prix_app/widgets/detail_releve.dart';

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

RelevePrix _releve({
  int ageJours = 16,
  String statut = 'signale',
  List<ReleveSignalement> signalements = const [],
}) {
  final jour = DateTime.now().subtract(Duration(days: ageJours));
  return RelevePrix(
    id: 1,
    valeur: 3200,
    dateReleve: DateTime(jour.year, jour.month, jour.day),
    statut: statut,
    produit: _produit,
    marche: _marche,
    createdAt: DateTime(jour.year, jour.month, jour.day, 14, 32),
    signalements: signalements,
  );
}

class _Hote extends StatelessWidget {
  const _Hote({
    required this.releve,
    required this.actions,
    required this.dejaAujourdhui,
    required this.estDernier,
    this.onResultat,
  });

  final RelevePrix releve;
  final bool actions;
  final bool dejaAujourdhui;
  final bool estDernier;
  final ValueChanged<DetailReleveAction?>? onResultat;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () async {
            final action = await afficherDetailReleve(
              context,
              releve: releve,
              actions: actions,
              dejaAujourdhui: dejaAujourdhui,
              estDernier: estDernier,
            );
            onResultat?.call(action);
          },
          child: const Text('Ouvrir la fiche'),
        ),
      ),
    );
  }
}

Future<void> _ouvrir(
  WidgetTester tester,
  RelevePrix releve, {
  bool actions = true,
  bool dejaAujourdhui = false,
  bool estDernier = true,
  ValueChanged<DetailReleveAction?>? onResultat,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: _Hote(
        releve: releve,
        actions: actions,
        dejaAujourdhui: dejaAujourdhui,
        estDernier: estDernier,
        onResultat: onResultat,
      ),
    ),
  );
  await tester.tap(find.text('Ouvrir la fiche'));
  await tester.pumpAndSettle();
}

void main() async {
  await initializeDateFormatting('fr_FR');

  testWidgets('affiche le produit, la date, l’heure et le statut obsolète', (
    tester,
  ) async {
    final releve = _releve(
      signalements: [
        ReleveSignalement(
          type: 'prix_obsolete',
          dateDetection: DateTime(2026, 12, 5, 3),
        ),
      ],
    );
    await _ouvrir(tester, releve);

    expect(find.text('Riz local'), findsOneWidget);
    expect(find.text('Céréales · par kg'), findsOneWidget);
    expect(find.text(formaterPrix(3200)), findsOneWidget);
    expect(find.text('Obsolète'), findsOneWidget);
    expect(find.text(formaterDate(releve.dateReleve)), findsOneWidget);
    expect(find.textContaining('14:32'), findsOneWidget);
    expect(find.textContaining('Prix obsolète depuis'), findsOneWidget);
    expect(find.text('Le prix n’a pas changé'), findsOneWidget);
    expect(find.text('Saisir un autre prix'), findsOneWidget);
  });

  testWidgets('en lecture seule, aucune action n’est proposée', (tester) async {
    await _ouvrir(tester, _releve(), actions: false);

    expect(find.text('Le prix n’a pas changé'), findsNothing);
    expect(find.text('Saisir un autre prix'), findsNothing);
  });

  testWidgets('un relevé déjà saisi aujourd’hui ne peut pas être renouvelé', (
    tester,
  ) async {
    await _ouvrir(tester, _releve(), dejaAujourdhui: true);

    expect(
      find.textContaining('déjà été enregistré aujourd’hui'),
      findsOneWidget,
    );
    expect(find.text('Le prix n’a pas changé'), findsNothing);
    expect(find.text('Saisir un autre prix'), findsNothing);
  });

  testWidgets('un relevé remplacé par un plus récent ne propose pas de renouveler', (
    tester,
  ) async {
    await _ouvrir(tester, _releve(), estDernier: false);

    expect(find.textContaining('plus récent existe déjà'), findsOneWidget);
    expect(find.text('Le prix n’a pas changé'), findsNothing);
  });

  testWidgets('un relevé encore récent n’a pas besoin d’être confirmé', (
    tester,
  ) async {
    await _ouvrir(tester, _releve(ageJours: 2, statut: 'valide'));

    expect(find.textContaining('encore récent'), findsOneWidget);
    expect(find.text('Le prix n’a pas changé'), findsNothing);
    expect(find.text('Saisir un autre prix'), findsOneWidget);
  });

  testWidgets('le bouton de confirmation renvoie l’action attendue', (
    tester,
  ) async {
    DetailReleveAction? resultat;
    await _ouvrir(
      tester,
      _releve(),
      onResultat: (action) => resultat = action,
    );

    await tester.tap(find.text('Le prix n’a pas changé'));
    await tester.pumpAndSettle();

    expect(resultat, DetailReleveAction.renouveler);
  });
}
