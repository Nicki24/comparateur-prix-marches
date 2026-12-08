import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/marche.dart';
import '../models/produit.dart';
import '../models/releve_prix.dart';
import '../services/marche_service.dart';
import '../services/produit_service.dart';
import '../services/releve_service.dart';
import '../theme/app_theme.dart';
import '../utils/formats.dart';
import '../widgets/confirmation_abandon.dart';
import '../widgets/etats.dart';
import '../widgets/marketscope_header.dart';
import '../widgets/ms_anim.dart';
import '../widgets/ms_button.dart';
import '../widgets/ms_card.dart';
import '../widgets/ms_decor.dart';
import '../utils/mise_en_page.dart';

/// Formulaire de saisie d'un relevé de prix (contributeur).
class SaisieReleveScreen extends StatefulWidget {
  const SaisieReleveScreen({
    super.key,
    this.produitInitial,
    this.marcheInitial,
    this.valeurInitiale,
  });

  /// Valeurs proposées quand le formulaire part d'un relevé existant
  /// (« Saisir un autre prix »). Elles restent entièrement modifiables.
  final Produit? produitInitial;
  final Marche? marcheInitial;
  final double? valeurInitiale;

  @override
  State<SaisieReleveScreen> createState() => _SaisieReleveScreenState();
}

class _SaisieReleveScreenState extends State<SaisieReleveScreen> {
  final _formulaire = GlobalKey<FormState>();
  final _prixController = TextEditingController();
  final _commentaireController = TextEditingController();

  late Future<List<Produit>> _futurProduits;
  late Future<List<Marche>> _futurMarches;

  Produit? _produitChoisi;
  Marche? _marcheChoisi;
  DateTime _date = DateTime.now();

  /// Vrai dès que l'utilisateur touche au formulaire (même s'il efface
  /// ensuite son texte) : on ne veut jamais perdre une saisie sans prévenir.
  bool _modifie = false;
  bool _autoriserSortie = false;

  bool get _aDesModifications => _modifie;

  bool _enChargement = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    // Rempli avant l'écouteur : préremplir n'est pas une modification.
    final valeurInitiale = widget.valeurInitiale;
    if (valeurInitiale != null) {
      _prixController.text = _formaterValeurSaisie(valeurInitiale);
    }
    _prixController.addListener(_marquerModifie);
    _commentaireController.addListener(_marquerModifie);
    _produitChoisi = widget.produitInitial;
    _marcheChoisi = widget.marcheInitial;
    _futurProduits = ProduitService.lister().then(_resoudreProduit);
    _futurMarches = MarcheService.lister().then(_resoudreMarche);
  }

  String _formaterValeurSaisie(double valeur) {
    if (valeur == valeur.roundToDouble()) {
      return valeur.toStringAsFixed(0);
    }
    return valeur
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  /// Remplace le produit prérempli par l'instance de la liste chargée :
  /// les menus déroulants comparent les valeurs par identité.
  List<Produit> _resoudreProduit(List<Produit> liste) {
    final initial = widget.produitInitial;
    if (initial == null) {
      return liste;
    }
    for (final produit in liste) {
      if (produit.id == initial.id) {
        if (mounted) {
          setState(() => _produitChoisi = produit);
        }
        return liste;
      }
    }
    // Produit désactivé depuis : on le conserve pour ne pas perdre la saisie.
    if (mounted) {
      setState(() => _produitChoisi = initial);
    }
    return [...liste, initial];
  }

  List<Marche> _resoudreMarche(List<Marche> liste) {
    final initial = widget.marcheInitial;
    if (initial == null) {
      return liste;
    }
    for (final marche in liste) {
      if (marche.id == initial.id) {
        if (mounted) {
          setState(() => _marcheChoisi = marche);
        }
        return liste;
      }
    }
    if (mounted) {
      setState(() => _marcheChoisi = initial);
    }
    return [...liste, initial];
  }

  @override
  void dispose() {
    _prixController.removeListener(_marquerModifie);
    _commentaireController.removeListener(_marquerModifie);
    _prixController.dispose();
    _commentaireController.dispose();
    super.dispose();
  }

  void _marquerModifie() {
    if (!_modifie && mounted) {
      setState(() => _modifie = true);
    }
  }

  void _choisirProduit(Produit? produit) {
    setState(() {
      _modifie = true;
      _produitChoisi = produit;
    });
  }

  void _choisirMarche(Marche? marche) {
    setState(() {
      _modifie = true;
      _marcheChoisi = marche;
    });
  }

  /// Laisse le route se fermer, après un rebuild pour que [PopScope]
  /// voie bien `canPop: true`.
  void _autoriserEtFermer() {
    if (_autoriserSortie || !mounted) {
      return;
    }
    setState(() => _autoriserSortie = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  Future<void> _quitter() async {
    if (_autoriserSortie) {
      return;
    }
    if (!_aDesModifications) {
      Navigator.of(context).pop();
      return;
    }
    if (!await confirmerAbandonModifications(context)) {
      return;
    }
    _autoriserEtFermer();
  }

  Future<void> _choisirDate() async {
    final choix = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      helpText: 'Date du relevé',
    );
    if (choix != null) {
      setState(() {
        _date = choix;
        _modifie = true;
      });
    }
  }

  Future<void> _soumettre() async {
    if (!(_formulaire.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _enChargement = true;
      _erreur = null;
    });

    try {
      final releve = await ReleveService.creer(
        produitId: _produitChoisi!.id,
        marcheId: _marcheChoisi!.id,
        valeur: double.parse(_prixController.text.trim().replaceAll(',', '.')),
        dateReleve: _date,
        commentaire: _commentaireController.text.trim().isEmpty
            ? null
            : _commentaireController.text.trim(),
      );

      if (!mounted) {
        return;
      }
      await _confirmerEnvoi(releve);
      if (!mounted) {
        return;
      }
      _autoriserEtFermer();
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _erreur = e.toString().replaceFirst('ApiException: ', '');
        _enChargement = false;
      });
    }
  }

  Future<void> _confirmerEnvoi(RelevePrix releve) async {
    final quand = formaterDateHeure(
      releve.dateReleve,
      heure: releve.createdAt,
    );
    final message = releve.estSignale
        ? 'Relevé enregistré le $quand, mais un prix anormal a été détecté. '
            'Il sera vérifié par un administrateur.'
        : 'Relevé de ${formaterPrix(releve.valeur)} enregistré le $quand. '
            'Merci pour votre contribution !';

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          releve.estSignale ? PhosphorIconsRegular.warning : PhosphorIconsRegular.checkCircle,
          color: releve.estSignale ? Colors.orange : Colors.green,
        ),
        title: Text(releve.estSignale ? 'Prix signalé' : 'Relevé enregistré'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Tant que le formulaire est rempli, Retour ne ferme pas l'écran :
      // on demande d'abord confirmation.
      canPop: _autoriserSortie || !_aDesModifications,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          await _quitter();
        }
      },
      child: Scaffold(
        appBar: const MarketScopeHeader(titre: 'Nouveau relevé de prix'),
      body: MsDecorFond(
        child: ListView(
          padding: MiseEnPage.padding(
    context, const EdgeInsets.all(AppSpacing.md)),
          children: [
            MsApparition(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.ink, AppColors.ink2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius:
                      BorderRadius.circular(AppRadius.sheet),
                ),
                child: const Stack(
                  children: [
                    Positioned(
                      top: -40,
                      right: -30,
                      child: _HaloSaisie(),
                    ),
                    Row(
                      children: [
                        _IconeSaisie(),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Un relevé par produit, marché et jour',
                                style: TextStyle(
                                  color: AppColors.onInk,
                                  fontFamily: AppFonts.sans,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Si vous avez déjà enregistré ce produit dans ce marché aujourd’hui, le serveur vous le signalera.',
                                style: TextStyle(
                                  color: AppColors.onInkMuted,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Form(
              key: _formulaire,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionReleve(
                      etape: '1',
                      titre: 'Quel produit ? Dans quel marché ?'),
                  MsApparition(
                    child: _ChampProduit(
                      futurProduits: _futurProduits,
                      produit: _produitChoisi,
                      onChanged: _choisirProduit,
                    ),
                  ),
                  const SizedBox(height: 12),
                  MsApparition(
                    delai: Duration(milliseconds: 60),
                    child: _ChampMarche(
                      futurMarches: _futurMarches,
                      marche: _marcheChoisi,
                      onChanged: _choisirMarche,
                    ),
                  ),
                  const _SectionReleve(
                      etape: '2', titre: 'Quel prix ? Quelle date ?'),
                  MsApparition(
                    child: TextFormField(
                      controller: _prixController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Prix observé (Ariary)',
                        hintText: 'Ex. 3200',
                        prefixIcon: const Icon(
                            PhosphorIconsRegular.money),
                        suffixText:
                            _produitChoisi?.uniteMesure.isNotEmpty ==
                                    true
                                ? '/ ${_produitChoisi!.uniteMesure}'
                                : null,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Veuillez saisir le prix observé.';
                        }
                        final prix = double.tryParse(v
                            .trim()
                            .replaceAll(',', '.'));
                        if (prix == null || prix <= 0) {
                          return 'Le prix doit être un nombre supérieur à 0.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  MsApparition(
                    child: MarketScopeCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              PhosphorIconsRegular.calendarBlank,
                              size: 19,
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Date et heure du relevé',
                                  style: TextStyle(
                                      fontWeight:
                                          FontWeight.w600,
                                      fontSize: 13.5),
                                ),
                                Text(
                                  formaterDate(_date),
                                  style: TextStyle(
                                    fontFamily: AppFonts.mono,
                                    fontSize: 12.5,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                const Text(
                                  'Heure automatique à l’envoi',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _choisirDate,
                            child: const Text('Modifier'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const _SectionReleve(
                      etape: '3',
                      titre: 'Précisions (facultatif)'),
                  TextField(
                    controller: _commentaireController,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Commentaire',
                      hintText:
                          'État du produit, qualité, précisions…',
                      prefixIcon:
                          Icon(PhosphorIconsRegular.note),
                    ),
                    maxLines: 2,
                  ),
                  if (_erreur != null) ...[
                    const SizedBox(height: 12),
                    MarketScopeErrorBanner(
                        message: _erreur!),
                  ],
                  const SizedBox(height: 20),
                  MarketScopeButton(
                    label: 'Envoyer le relevé',
                    icone: PhosphorIconsRegular.paperPlaneRight,
                    enChargement: _enChargement,
                    onPressed:
                        _enChargement ? null : _soumettre,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _ChampProduit extends StatelessWidget {
  const _ChampProduit({
    required this.futurProduits,
    required this.produit,
    required this.onChanged,
  });

  final Future<List<Produit>> futurProduits;
  final Produit? produit;
  final ValueChanged<Produit?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Produit>>(
      future: futurProduits,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError || (snapshot.data ?? []).isEmpty) {
          return const ContenuVide(
            message: 'Aucun produit disponible.',
            icone: PhosphorIconsRegular.squaresFour,
          );
        }
        final produits = snapshot.data!;
        return DropdownButtonFormField<Produit>(
          value: produit,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Produit',
            prefixIcon: Icon(PhosphorIconsRegular.squaresFour),
          ),
          items: [
            for (final p in produits)
              DropdownMenuItem(value: p, child: Text(p.nom)),
          ],
          onChanged: onChanged,
          validator: (v) => v == null ? 'Choisissez un produit.' : null,
        );
      },
    );
  }
}

/// En-tête de section du formulaire : étape numérotée en mono.
class _SectionReleve extends StatelessWidget {
  const _SectionReleve({required this.etape, required this.titre});

  final String etape;
  final String titre;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.green.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(
              etape,
              style: stylePrix(taille: 11.5, couleur: AppColors.green),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            titre,
            style: theme.textTheme.titleSmall?.copyWith(
              fontFamily: AppFonts.display,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(
              color: theme.brightness == Brightness.dark
                  ? AppColors.darkLine
                  : AppColors.line,
            ),
          ),
        ],
      ),
    );
  }
}

class _HaloSaisie extends StatelessWidget {
  const _HaloSaisie();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      height: 150,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            AppColors.greenLight.withValues(alpha: 0.14),
            AppColors.greenLight.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }
}

class _IconeSaisie extends StatelessWidget {
  const _IconeSaisie();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.green.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        PhosphorIconsRegular.receipt,
        color: AppColors.greenLight,
        size: 22,
      ),
    );
  }
}

// Bouton d'envoi : désormais MarketScopeButton (vert uni).
// L'ancien dégradé vert→encre a été supprimé (charte sobre).

class _ChampMarche extends StatelessWidget {
  const _ChampMarche({
    required this.futurMarches,
    required this.marche,
    required this.onChanged,
  });

  final Future<List<Marche>> futurMarches;
  final Marche? marche;
  final ValueChanged<Marche?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Marche>>(
      future: futurMarches,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError || (snapshot.data ?? []).isEmpty) {
          return const ContenuVide(
            message: 'Aucun marché disponible.',
            icone: PhosphorIconsRegular.storefront,
          );
        }
        final marches = snapshot.data!;
        return DropdownButtonFormField<Marche>(
          value: marche,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Marché',
            prefixIcon: Icon(PhosphorIconsRegular.storefront),
          ),
          items: [
            for (final m in marches)
              DropdownMenuItem(value: m, child: Text(m.nom)),
          ],
          onChanged: onChanged,
          validator: (v) => v == null ? 'Choisissez un marché.' : null,
        );
      },
    );
  }
}