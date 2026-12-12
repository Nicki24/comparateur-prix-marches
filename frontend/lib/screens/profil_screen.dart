import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/releve_prix.dart';
import '../services/api_client.dart';
import '../services/export_service.dart';
import '../services/preferences_app.dart';
import '../services/rafraichissement.dart';
import '../services/releve_service.dart';
import '../services/session.dart';
import '../theme/app_theme.dart';
import '../utils/formats.dart';
import '../widgets/compteur_anime.dart';
import '../widgets/logo.dart';
import '../widgets/ms_anim.dart';
import '../widgets/ms_card.dart';
import '../widgets/ms_decor.dart';
import 'admin_gestion_screen.dart';
import 'mes_releves_screen.dart';
import 'saisie_releve_screen.dart';
import 'signalements_screen.dart';
import '../utils/mise_en_page.dart';

/// Vue de l'utilisateur connecté : profil + actions selon le rôle.
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  bool _enDeconnexion = false;
  bool _enExport = false;

  /// Télécharge l'export CSV puis ouvre la feuille de partage (Android)
  /// ou le téléchargement (web). Un seul export à la fois.
  Future<void> _exporterReleves() async {
    if (_enExport) {
      return;
    }
    setState(() => _enExport = true);
    final messager = ScaffoldMessenger.of(context);
    try {
      final nom = await ExportService.exporterReleves();
      messager.showSnackBar(
        SnackBar(content: Text('Export prêt : $nom')),
      );
    } on ApiException catch (e) {
      messager.showSnackBar(
        SnackBar(content: Text('Export impossible : ${e.message}')),
      );
    } catch (_) {
      messager.showSnackBar(
        const SnackBar(
          content: Text('Export impossible : le fichier n’a pas pu être '
              'partagé. Réessayez.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _enExport = false);
      }
    }
  }

  Future<void> _deconnecter() async {
    if (_enDeconnexion) {
      return;
    }
    if (!await _confirmerDeconnexion()) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _enDeconnexion = true);
    await Session.instance.deconnecter();
    if (!mounted) {
      return;
    }
    setState(() => _enDeconnexion = false);
  }

  /// Alerte affichée avant de couper la session, pour les contributeurs
  /// comme pour les administrateurs.
  Future<bool> _confirmerDeconnexion() async {
    final estAdmin = Session.instance.user?.estAdmin ?? false;
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          PhosphorIconsRegular.signOut,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: const Text('Se déconnecter ?'),
        content: Text(
          estAdmin
              ? 'Vous êtes connecté en tant qu’administrateur. '
                  'Vos modifications sont déjà enregistrées, mais vous '
                  'devrez vous reconnecter pour continuer à les gérer.'
              : 'Vous allez quitter votre session contributeur. '
                  'Vos relevés restent enregistrés et vous pourrez '
                  'vous reconnecter à tout moment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Rester connecté'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    return confirme ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = Session.instance.user!;
    final estAdmin = Session.instance.user!.estAdmin;

    return MsDecorFond(
      densite: 0.7,
      child: ListView(
        padding: MiseEnPage.padding(
          context,
          const EdgeInsets.all(AppSpacing.md),
          boutonsFlottants: 1,
        ),
        children: [
          const SizedBox(height: 8),
          MsApparition(
            child: MarketScopeCard(
              child: Row(
                children: [
                  const LogoMarque(taille: 64, ombre: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontFamily: AppFonts.display,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme
                                .colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (estAdmin
                                    ? AppColors.saffron
                                    : theme.colorScheme.primary)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                                AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                estAdmin
                                    ? PhosphorIconsRegular.shieldStar
                                    : PhosphorIconsRegular.carrot,
                                size: 13,
                                color: estAdmin
                                    ? AppColors.saffron
                                    : theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                estAdmin
                                    ? 'Administrateur'
                                    : 'Contributeur actif',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: estAdmin
                                      ? AppColors.saffron
                                      : theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const MsApparition(
            delai: Duration(milliseconds: 60),
            child: _StatsContributeur(),
          ),
          const SizedBox(height: AppSpacing.lg),
          MsApparition(
            delai: const Duration(milliseconds: 120),
            child: MarketScopeSectionTitle(
              titre: 'Contributions',
              icone: PhosphorIconsRegular.receipt,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          MsCascade(
            index: 1,
            child: _ActionTile(
              icone: PhosphorIconsRegular.notePencil,
              titre: 'Saisir un relevé de prix',
              sousTitre:
                  'Quel produit ? Dans quel marché ? À quel prix ?',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const SaisieReleveScreen()),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          MsCascade(
            index: 2,
            child: _ActionTile(
              icone: PhosphorIconsRegular.clockCounterClockwise,
              titre: 'Mes relevés',
              sousTitre: 'Produit · marché · prix · date · statut',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const MesRelevesScreen()),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const MsApparition(
            child: MarketScopeSectionTitle(
              titre: 'Préférences',
              icone: PhosphorIconsRegular.gear,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          MsApparition(
            child: MarketScopeCard(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Theme.of(context).brightness ==
                                  Brightness.dark
                              ? PhosphorIconsRegular.moon
                              : PhosphorIconsRegular.sun,
                          size: 19,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Apparence',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14),
                            ),
                            Text(
                              'Clair · sombre · système',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: theme
                                      .colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.light,
                            tooltip: 'Clair',
                            icon: Icon(PhosphorIconsRegular.sun,
                                size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            tooltip: 'Sombre',
                            icon: Icon(PhosphorIconsRegular.moon,
                                size: 16),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            tooltip: 'Système',
                            icon: Icon(PhosphorIconsRegular.gearSix,
                                size: 16),
                          ),
                        ],
                        selected: {PreferencesApp.instance.themeMode},
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onSelectionChanged: (s) =>
                            PreferencesApp.instance.changerTheme(s.first),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (estAdmin) ...[
            const SizedBox(height: AppSpacing.lg),
            const MarketScopeSectionTitle(
              titre: 'Administration',
              icone: PhosphorIconsRegular.shieldStar,
            ),
            const SizedBox(height: AppSpacing.sm),
            MsCascade(
              index: 3,
              child: _ActionTile(
                icone: PhosphorIconsRegular.warning,
                titre: 'Relevés signalés',
                sousTitre:
                    'Prix anormaux · prix obsolètes · écarts',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            const SignalementsScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            MsCascade(
              index: 4,
              child: _ActionTile(
                icone: PhosphorIconsRegular.storefront,
                titre: 'Gestion des marchés',
                sousTitre: 'Créer · modifier · désactiver',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AdminGestionScreen(
                          type: AdminGestionType.marches),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            MsCascade(
              index: 5,
              child: _ActionTile(
                icone: PhosphorIconsRegular.squaresFour,
                titre: 'Gestion des produits',
                sousTitre: 'Créer · modifier · désactiver',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AdminGestionScreen(
                          type: AdminGestionType.produits),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            MsCascade(
              index: 6,
              child: _ActionTile(
                icone: PhosphorIconsRegular.fileCsv,
                titre: 'Exporter les relevés (CSV)',
                sousTitre: _enExport
                    ? 'Préparation du fichier…'
                    : 'Tous les relevés · ouvrable dans Excel',
                enCours: _enExport,
                onTap: _exporterReleves,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            onPressed: _enDeconnexion ? null : _deconnecter,
            icon: _enDeconnexion
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child:
                        CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(PhosphorIconsRegular.signOut, size: 18),
            label: const Text('Se déconnecter'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 50),
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(
                  color: theme.colorScheme.error
                      .withValues(alpha: 0.4)),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icone,
    required this.titre,
    required this.sousTitre,
    required this.onTap,
    this.enCours = false,
  });

  final IconData icone;
  final String titre;
  final String sousTitre;
  final VoidCallback onTap;

  /// Action en cours : la tuile est désactivée et affiche un indicateur.
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.brightness == Brightness.dark
          ? AppColors.darkSurface
          : AppColors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enCours ? null : onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.brightness == Brightness.dark
                  ? AppColors.darkLine
                  : AppColors.line,
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icone, color: AppColors.green, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titre,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sousTitre,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (enCours)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Export en cours',
                  ),
                )
              else
                const Icon(PhosphorIconsRegular.caretRight,
                    color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Statistiques de contribution de l'utilisateur connecté, issues de son
/// historique personnel : relevés soumis, produits et marchés distincts.
class _StatsContributeur extends StatefulWidget {
  const _StatsContributeur();

  @override
  State<_StatsContributeur> createState() => _StatsContributeurState();
}

class _StatsContributeurState extends State<_StatsContributeur> {
  late Future<({List<RelevePrix> releves, int total})> _futur;

  @override
  void initState() {
    super.initState();
    _futur = ReleveService.mesRelevesAvecTotal();
    Rafraichissement.instance.addListener(_actualiser);
  }

  @override
  void dispose() {
    Rafraichissement.instance.removeListener(_actualiser);
    super.dispose();
  }

  void _actualiser() {
    if (!mounted) {
      return;
    }
    setState(() => _futur = ReleveService.mesRelevesAvecTotal());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<({List<RelevePrix> releves, int total})>(
      future: _futur,
      builder: (context, snapshot) {
        final releves = snapshot.data?.releves ?? const <RelevePrix>[];
        final produits = releves
            .map((r) => r.produit?.id)
            .whereType<int>()
            .toSet()
            .length;
        final marches = releves
            .map((r) => r.marche?.id)
            .whereType<int>()
            .toSet()
            .length;

        return Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: theme.brightness == Brightness.dark
                  ? [AppColors.darkPaper2, AppColors.darkSurface]
                  : [AppColors.paper2, AppColors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.brightness == Brightness.dark
                  ? AppColors.darkLine
                  : AppColors.line,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _TuileStat(
                    icone: PhosphorIconsRegular.chartLineUp,
                    couleur: AppColors.green,
                    valeur: snapshot.hasData ? snapshot.data!.total : null,
                    placeholder: '…',
                    label: 'Relevés soumis',
                  ),
                  _TuileStat(
                    icone: PhosphorIconsRegular.basket,
                    couleur: AppColors.saffron,
                    valeur: snapshot.hasData ? produits : null,
                    placeholder: '…',
                    label: 'Produits suivis',
                  ),
                  _TuileStat(
                    icone: PhosphorIconsRegular.storefront,
                    couleur: AppColors.terracotta,
                    valeur: snapshot.hasData ? marches : null,
                    placeholder: '…',
                    label: 'Marchés couverts',
                  ),
                ],
              ),
              if (snapshot.hasData) ...[
                const Divider(height: 24),
                _JalonContributeur(nbReleves: snapshot.data!.total),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Palier de contribution : progression animée vers le prochain jalon.
class _JalonContributeur extends StatelessWidget {
  const _JalonContributeur({required this.nbReleves});

  final int nbReleves;

  static const _seuils = [5, 25, 100];

  String get _palierActuel {
    if (nbReleves >= 100) return 'Contributeur expert';
    if (nbReleves >= 25) return 'Contributeur régulier';
    if (nbReleves >= 5) return 'Contributeur actif';
    return 'Nouveau contributeur';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    int? prochain;
    for (final s in _seuils) {
      if (nbReleves < s) {
        prochain = s;
        break;
      }
    }

    final int palierProchain;
    if (prochain == null) {
      palierProchain = 100;
    } else if (prochain >= 100) {
      palierProchain = 100;
    } else if (prochain >= 25) {
      palierProchain = 25;
    } else {
      palierProchain = 5;
    }

    final String palierNom;
    switch (palierProchain) {
      case 100:
        palierNom = 'Contributeur expert';
      case 25:
        palierNom = 'Contributeur régulier';
      default:
        palierNom = 'Contributeur actif';
    }

    final progression = (nbReleves / palierProchain).clamp(0.0, 1.0);
    final restant = palierProchain - nbReleves;
    final message = prochain != null
        ? 'Plus que $restant relevé${restant > 1 ? 's' : ''} '
            'pour devenir « $palierNom ».'
        : 'Palier maximum atteint : merci pour votre engagement !';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              PhosphorIconsRegular.trophy,
              size: 18,
              color: AppColors.saffron,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _palierActuel,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '$nbReleves/$palierProchain',
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: AppFonts.mono,
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progression),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 7,
              color: AppColors.green,
              backgroundColor:
                  isDark ? AppColors.darkPaper2 : AppColors.paper2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}

/// Tuile de statistique unique dans le profil (compteur animé).
class _TuileStat extends StatelessWidget {
  const _TuileStat({
    required this.icone,
    required this.couleur,
    required this.valeur,
    required this.label,
    this.placeholder = '—',
  });

  final IconData icone;
  final Color couleur;
  final num? valeur;
  final String label;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 20, color: couleur),
        const SizedBox(height: 6),
        if (valeur != null)
          CompteurAnime(
            valeur: valeur!,
            formater: formaterNombre,
            style: stylePrix(taille: 19, couleur: couleur),
          )
        else
          Text(placeholder, style: stylePrix(taille: 19, couleur: couleur)),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 10.5,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}