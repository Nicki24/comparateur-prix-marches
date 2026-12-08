import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/releve_prix.dart';
import '../screens/saisie_releve_screen.dart';
import '../services/releve_service.dart';
import '../theme/app_theme.dart';
import '../utils/formats.dart';
import 'ms_button.dart';
import 'produit_icone.dart';
import 'statut_badge.dart';

/// Action choisie depuis la fiche d'un relevé.
enum DetailReleveAction { renouveler, autrePrix }

/// Vrai si [releve] est le plus récent de sa série produit + marché.
bool estLeDernierReleve(RelevePrix releve, Iterable<RelevePrix> serie) {
  final siens = serie.where(
    (r) =>
        r.produit?.id == releve.produit?.id &&
        r.marche?.id == releve.marche?.id,
  );
  if (siens.isEmpty) {
    return true;
  }
  final plusRecent = siens
      .map((r) => DateTime(r.dateReleve.year, r.dateReleve.month, r.dateReleve.day))
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final sien = DateTime(
    releve.dateReleve.year,
    releve.dateReleve.month,
    releve.dateReleve.day,
  );
  return !sien.isBefore(plusRecent);
}

/// Vrai si un relevé du même produit et du même marché existe déjà le jour
/// de [reference] (aujourd'hui par défaut).
bool aDejaUnReleveLeJour(
  RelevePrix releve,
  Iterable<RelevePrix> serie, {
  DateTime? reference,
}) {
  final jour = reference ?? DateTime.now();
  return serie.any(
    (r) =>
        r.produit?.id == releve.produit?.id &&
        r.marche?.id == releve.marche?.id &&
        r.dateReleve.year == jour.year &&
        r.dateReleve.month == jour.month &&
        r.dateReleve.day == jour.day,
  );
}

/// Ouvre la fiche d'un relevé puis exécute l'action retenue.
///
/// [serie] doit contenir les relevés connus de l'utilisateur (au moins ceux
/// du même produit et du même marché) pour détecter un doublon du jour et
/// savoir si ce relevé est le plus récent.
Future<void> ouvrirDetailReleve(
  BuildContext context, {
  required RelevePrix releve,
  required Iterable<RelevePrix> serie,
  bool actions = true,
}) async {
  final action = await afficherDetailReleve(
    context,
    releve: releve,
    actions: actions,
    dejaAujourdhui: aDejaUnReleveLeJour(releve, serie),
    estDernier: estLeDernierReleve(releve, serie),
  );
  if (!context.mounted || action == null) {
    return;
  }
  switch (action) {
    case DetailReleveAction.renouveler:
      await _confirmerMemePrix(context, releve);
    case DetailReleveAction.autrePrix:
      await _saisirAutrePrix(context, releve);
  }
}

Future<void> _confirmerMemePrix(BuildContext context, RelevePrix releve) async {
  final messager = ScaffoldMessenger.of(context);
  try {
    await ReleveService.confirmerMemePrix(releve);
    if (!context.mounted) {
      return;
    }
    messager.showSnackBar(
      SnackBar(
        content: Text(
          'Prix confirmé aujourd’hui : ${formaterPrix(releve.valeur)} · '
          '${releve.marche?.nom ?? ''}',
        ),
      ),
    );
  } catch (e) {
    if (!context.mounted) {
      return;
    }
    messager.showSnackBar(
      SnackBar(content: Text(e.toString().replaceFirst('ApiException: ', ''))),
    );
  }
}

Future<void> _saisirAutrePrix(BuildContext context, RelevePrix releve) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SaisieReleveScreen(
        produitInitial: releve.produit,
        marcheInitial: releve.marche,
        valeurInitiale: releve.valeur,
      ),
    ),
  );
}

/// Ouvre la fiche en feuille glissante et renvoie l'action choisie.
Future<DetailReleveAction?> afficherDetailReleve(
  BuildContext context, {
  required RelevePrix releve,
  required bool dejaAujourdhui,
  required bool estDernier,
  bool actions = true,
}) {
  return showModalBottomSheet<DetailReleveAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FeuilleDetailReleve(
      releve: releve,
      actions: actions,
      dejaAujourdhui: dejaAujourdhui,
      estDernier: estDernier,
    ),
  );
}

class _FeuilleDetailReleve extends StatelessWidget {
  const _FeuilleDetailReleve({
    required this.releve,
    required this.actions,
    required this.dejaAujourdhui,
    required this.estDernier,
  });

  final RelevePrix releve;
  final bool actions;
  final bool dejaAujourdhui;
  final bool estDernier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final produit = releve.produit;
    final marche = releve.marche;

    final peutRenouveler = actions &&
        estDernier &&
        !dejaAujourdhui &&
        (releve.estObsolete || releve.joursAvantExpiration <= 3);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              10,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ProduitIcone(
                      nom: produit?.nom ?? '',
                      categorie: produit?.categorie,
                      taille: 46,
                      tailleIcone: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            produit?.nom ?? 'Produit',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _sousTitreProduit(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        formaterPrix(releve.valeur),
                        style: AppTextStyles.priceLarge.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    _badgeStatut(),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _texteValidite(releve),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: releve.estObsolete
                        ? theme.staleFg
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: releve.estObsolete
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: theme.dividerColor),
                const SizedBox(height: 10),
                if (marche != null)
                  _LigneDetail(
                    icone: PhosphorIconsRegular.storefront,
                    label: 'Marché',
                    valeur: marche.adresse.isEmpty
                        ? marche.nom
                        : '${marche.nom} · ${marche.adresse}',
                  ),
                _LigneDetail(
                  icone: PhosphorIconsRegular.calendarBlank,
                  label: 'Date du relevé',
                  valeur: formaterDate(releve.dateReleve),
                ),
                _LigneDetail(
                  icone: PhosphorIconsRegular.hourglass,
                  label: 'Ancienneté',
                  valeur: formaterAnciennete(releve.ageJours),
                ),
                _LigneDetail(
                  icone: PhosphorIconsRegular.clock,
                  label: 'Heure d’envoi',
                  valeur: releve.createdAt == null
                      ? 'Non disponible (ancien relevé)'
                      : '${formaterHeure(releve.createdAt!)} '
                          '(${formaterDate(releve.createdAt!)})',
                ),
                if (produit != null)
                  _LigneDetail(
                    icone: PhosphorIconsRegular.ruler,
                    label: 'Unité de mesure',
                    valeur: produit.uniteMesure.isEmpty
                        ? 'Non précisée'
                        : produit.uniteMesure,
                  ),
                if (releve.commentaire != null &&
                    releve.commentaire!.trim().isNotEmpty)
                  _LigneDetail(
                    icone: PhosphorIconsRegular.note,
                    label: 'Commentaire',
                    valeur: releve.commentaire!.trim(),
                  ),
                if (releve.signalements.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Signalements',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final signalement in releve.signalements)
                    _LigneDetail(
                      icone: signalement.estPrixAnormal
                          ? PhosphorIconsRegular.warning
                          : PhosphorIconsRegular.clockCountdown,
                      label: signalement.libelle,
                      valeur: signalement.dateDetection == null
                          ? 'Date inconnue'
                          : 'Détecté le ${formaterDateHeure(
                              signalement.dateDetection!,
                              heure: signalement.dateDetection,
                            )}',
                      couleur: signalement.estPrixAnormal
                          ? theme.alertFg
                          : theme.staleFg,
                    ),
                ],
                if (actions) ...[
                  const SizedBox(height: 14),
                  Divider(height: 1, color: theme.dividerColor),
                  const SizedBox(height: 14),
                  if (dejaAujourdhui)
                    _InfoAction(
                      icone: PhosphorIconsRegular.checkCircle,
                      couleur: theme.okFg,
                      fond: theme.okBg,
                      message: 'Un relevé a déjà été enregistré aujourd’hui '
                          'pour ce produit et ce marché.',
                    )
                  else if (!estDernier)
                    _InfoAction(
                      icone: PhosphorIconsRegular.info,
                      couleur: theme.colorScheme.onSurfaceVariant,
                      fond: theme.colorScheme.surfaceContainerHighest,
                      message: 'Un relevé plus récent existe déjà pour ce '
                          'produit et ce marché.',
                    )
                  else if (peutRenouveler)
                    MarketScopeButton(
                      label: 'Le prix n’a pas changé',
                      icone: PhosphorIconsRegular.checkCircle,
                      onPressed: () => Navigator.of(context)
                          .pop(DetailReleveAction.renouveler),
                    )
                  else
                    _InfoAction(
                      icone: PhosphorIconsRegular.shieldCheck,
                      couleur: theme.okFg,
                      fond: theme.okBg,
                      message: 'Ce relevé est encore récent : il reste valable '
                          'encore ${releve.joursAvantExpiration} jour'
                          '${releve.joursAvantExpiration > 1 ? 's' : ''}.',
                    ),
                  if (!dejaAujourdhui) ...[
                    const SizedBox(height: 8),
                    MarketScopeButton(
                      label: 'Saisir un autre prix',
                      icone: PhosphorIconsRegular.pencilSimple,
                      estSecondaire: true,
                      onPressed: () => Navigator.of(context)
                          .pop(DetailReleveAction.autrePrix),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _sousTitreProduit() {
    final produit = releve.produit;
    final parties = <String>[];
    if (produit != null && produit.categorie != null) {
      parties.add(produit.categorie!);
    }
    if (produit != null && produit.uniteMesure.isNotEmpty) {
      parties.add('par ${produit.uniteMesure}');
    }
    return parties.isEmpty ? 'Relevé de prix' : parties.join(' · ');
  }

  String _texteValidite(RelevePrix releve) {
    if (releve.estObsolete) {
      if (releve.estExpire) {
        final jours = releve.ageJours - joursValiditeReleve;
        return 'Prix obsolète depuis $jours jour${jours > 1 ? 's' : ''}.';
      }
      return 'Prix marqué obsolète par l’API.';
    }
    final restants = releve.joursAvantExpiration;
    if (restants <= 3) {
      return 'Ce prix ${formaterEcheance(restants)}.';
    }
    return 'Prix à jour · reste valable ${restants - 1} jour'
        '${restants - 1 > 1 ? 's' : ''}.';
  }

  Widget _badgeStatut() {
    if (releve.aPrixAnormal) {
      return const StatutBadge.alerte('Signalé — prix anormal');
    }
    if (releve.estObsolete) {
      return const StatutBadge.obsolete('Obsolète');
    }
    if (releve.estSignale) {
      return const StatutBadge.alerte('Signalé');
    }
    return const StatutBadge.ok('Validé');
  }
}

class _LigneDetail extends StatelessWidget {
  const _LigneDetail({
    required this.icone,
    required this.label,
    required this.valeur,
    this.couleur,
  });

  final IconData icone;
  final String label;
  final String valeur;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final teinte = couleur ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icone, size: 18, color: teinte),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  valeur,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoAction extends StatelessWidget {
  const _InfoAction({
    required this.icone,
    required this.couleur,
    required this.fond,
    required this.message,
  });

  final IconData icone;
  final Color couleur;
  final Color fond;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: fond,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 18, color: couleur),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: AppFonts.sans,
                fontSize: 12.5,
                height: 1.35,
                color: couleur,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
