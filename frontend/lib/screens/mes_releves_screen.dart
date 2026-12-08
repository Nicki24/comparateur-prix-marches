import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/releve_prix.dart';
import '../services/releve_service.dart';
import '../services/rafraichissement.dart';
import '../theme/app_theme.dart';
import '../utils/formats.dart';
import '../widgets/detail_releve.dart';
import '../widgets/etats.dart';
import '../widgets/marketscope_header.dart';
import '../widgets/ms_anim.dart';
import '../widgets/ms_card.dart';
import '../widgets/ms_decor.dart';
import '../widgets/produit_icone.dart';
import '../widgets/statut_badge.dart';
import '../utils/mise_en_page.dart';

/// Historique personnel des relevés de l'utilisateur connecté.
/// Lecture seule : un relevé est immuable après envoi (règle métier).
class MesRelevesScreen extends StatefulWidget {
  const MesRelevesScreen({super.key});

  @override
  State<MesRelevesScreen> createState() => _MesRelevesScreenState();
}

class _MesRelevesScreenState extends State<MesRelevesScreen> {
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

  Future<void> _recharger() async {
    setState(() {
      _futur = ReleveService.mesRelevesAvecTotal();
    });
    await _futur;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const MarketScopeHeader(),
      body: MsDecorFond(
        densite: 0.6,
        child: FutureBuilder<({List<RelevePrix> releves, int total})>(
          future: _futur,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Chargement();
            }
            if (snapshot.hasError) {
              return ErreurMessage(
                message: snapshot.error.toString(),
                onReessayer: _recharger,
              );
            }

            final releves = snapshot.data?.releves ?? const <RelevePrix>[];
            final total = snapshot.data?.total ?? releves.length;
            if (releves.isEmpty) {
              return const ContenuVide(
                titre: 'Aucun relevé',
                message: 'Aucun relevé pour le moment. '
                    'Saisissez votre premier prix sur le terrain.',
                icone: PhosphorIconsRegular.notePencil,
              );
            }

            final nbAnomalies = releves.where((r) => r.aPrixAnormal).length;
            final nbObsoletes = releves
                .where((r) => r.estObsolete && !r.aPrixAnormal)
                .length;
            final nbValides = releves.length - nbAnomalies - nbObsoletes;
            final morceaux = <String>[
              '${formaterNombre(total)} relevé${total > 1 ? 's' : ''}',
              '$nbValides valide${nbValides > 1 ? 's' : ''}',
              if (nbAnomalies > 0) '$nbAnomalies à vérifier',
              if (nbObsoletes > 0)
                '$nbObsoletes obsolète${nbObsoletes > 1 ? 's' : ''}',
              if (total > releves.length)
                '${releves.length} plus récents affichés',
            ];

            return RefreshIndicator(
              color: theme.marque,
              onRefresh: _recharger,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: MiseEnPage.padding(
    context, const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xl),
                  boutonsFlottants: 2),
                itemCount: releves.length + 1,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const MarketScopeSectionTitle(
                          titre: 'Mes relevés',
                          padding: EdgeInsets.zero,
                        ),
                        const SizedBox(height: 2),
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: 4),
                          child: Text(
                            morceaux.join(' · '),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(
                              color: theme.colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  final r = releves[index - 1];
                  return MsCascade(
                    index: (index - 1) % 7,
                    child: MarketScopeCard(
                      onTap: () => ouvrirDetailReleve(
                        context,
                        releve: r,
                        serie: releves,
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm),
                      child: Row(
                        children: [
                          ProduitIcone(
                            nom: r.produit?.nom ?? '',
                            categorie:
                                r.produit?.categorie,
                            taille: 42,
                            tailleIcone: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        r.produit?.nom ??
                                            'Produit',
                                        maxLines: 1,
                                        overflow:
                                            TextOverflow.ellipsis,
                                        style: theme
                                            .textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight:
                                              FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formaterPrix(r.valeur),
                                      style: AppTextStyles
                                          .priceSmall
                                          .copyWith(
                                        color: r.estSignale
                                            ? theme.alertFg
                                            : theme.colorScheme
                                                .onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${r.marche?.nom ?? 'Marché'} · Relevé le ${formaterDateHeure(r.dateReleve, heure: r.createdAt)}',
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(
                                    color: theme.colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                if (r.commentaire != null &&
                                    r.commentaire!
                                        .isNotEmpty)
                                  Text(
                                    r.commentaire!,
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow.ellipsis,
                                    style: theme
                                        .textTheme.bodySmall
                                        ?.copyWith(
                                      color: theme.colorScheme
                                          .onSurfaceVariant
                                          .withValues(
                                              alpha: 0.75),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                if (r.aPrixAnormal)
                                  const StatutBadge.alerte(
                                      'Signalé — à vérifier')
                                else if (r.estObsolete)
                                  const StatutBadge.obsolete(
                                      'Obsolète — à rafraîchir')
                                else if (r.estSignale)
                                  const StatutBadge.alerte(
                                      'Signalé — en vérification')
                                else
                                  const StatutBadge.ok('Validé'),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.6),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}