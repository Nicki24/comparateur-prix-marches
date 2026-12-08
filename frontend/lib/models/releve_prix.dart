import 'marche.dart';
import 'produit.dart';

/// Durée de validité d'un relevé, alignée sur la règle de l'API :
/// au-delà de 14 jours, le prix est considéré comme obsolète.
const int joursValiditeReleve = 14;

/// Signalement rattaché à un relevé (prix anormal ou prix obsolète).
class ReleveSignalement {
  const ReleveSignalement({required this.type, this.dateDetection});

  final String type;
  final DateTime? dateDetection;

  bool get estPrixAnormal => type == 'prix_anormal';

  bool get estPrixObsolete => type == 'prix_obsolete';

  String get libelle => estPrixAnormal ? 'Prix anormal' : 'Prix obsolète';

  factory ReleveSignalement.fromJson(Map<String, dynamic> json) {
    return ReleveSignalement(
      type: json['type_anomalie'] as String? ?? '',
      dateDetection: json['date_detection'] is String
          ? DateTime.tryParse(json['date_detection'] as String)?.toLocal()
          : null,
    );
  }
}

class RelevePrix {
  const RelevePrix({
    required this.id,
    required this.valeur,
    required this.dateReleve,
    required this.statut,
    this.commentaire,
    this.produit,
    this.marche,
    this.createdAt,
    this.signalements = const [],
  });

  final int id;
  final double valeur;
  final DateTime dateReleve;
  final String statut;
  final String? commentaire;
  final Produit? produit;
  final Marche? marche;

  /// Heure d'enregistrement du relevé, automatiquement fournie par l'API.
  final DateTime? createdAt;

  /// Signalements connus (chargés par `/mes-releves`, absents des routes
  /// publiques). Permet de distinguer « prix anormal » de « prix obsolète ».
  final List<ReleveSignalement> signalements;

  bool get estSignale => statut == 'signale';

  bool get aPrixAnormal => signalements.any((s) => s.estPrixAnormal);

  bool get estObsoleteSignale => signalements.any((s) => s.estPrixObsolete);

  /// Date choisie par le contributeur, associée à l'heure d'enregistrement.
  DateTime get dateHeureReleve {
    final heure = createdAt;
    if (heure == null) {
      return dateReleve;
    }
    return DateTime(
      dateReleve.year,
      dateReleve.month,
      dateReleve.day,
      heure.hour,
      heure.minute,
      heure.second,
    );
  }

  /// Nombre de jours écoulés depuis la date du relevé.
  int ageJoursLe(DateTime reference) {
    final jour = DateTime(dateReleve.year, dateReleve.month, dateReleve.day);
    final aujourdhui = DateTime(reference.year, reference.month, reference.day);
    return aujourdhui.difference(jour).inDays;
  }

  int get ageJours => ageJoursLe(DateTime.now());

  bool estExpireLe(DateTime reference) =>
      ageJoursLe(reference) > joursValiditeReleve;

  bool get estExpire => estExpireLe(DateTime.now());

  /// Vrai dès que le prix n'est plus représentatif : soit la règle des
  /// 14 jours est dépassée, soit l'API l'a déjà signalé comme obsolète.
  bool get estObsolete => estExpire || estObsoleteSignale;

  /// Jours restants avant l'obsolescence (0 ou négatif si déjà expiré).
  /// Le relevé devient obsolète au 15e jour.
  int joursAvantExpirationLe(DateTime reference) =>
      (joursValiditeReleve + 1) - ageJoursLe(reference);

  int get joursAvantExpiration => joursAvantExpirationLe(DateTime.now());

  DateTime? get dateSignalementObsolete {
    for (final signalement in signalements) {
      if (signalement.estPrixObsolete) {
        return signalement.dateDetection;
      }
    }
    return null;
  }

  factory RelevePrix.fromJson(Map<String, dynamic> json) {
    return RelevePrix(
      id: json['id'] as int,
      valeur: (json['valeur'] as num).toDouble(),
      dateReleve: json['date_releve'] is String
          ? DateTime.parse(json['date_releve'] as String)
          : DateTime.now(),
      statut: json['statut'] as String? ?? 'valide',
      commentaire: json['commentaire'] as String?,
      produit: json['produit'] is Map<String, dynamic>
          ? Produit.fromJson(json['produit'] as Map<String, dynamic>)
          : null,
      marche: json['marche'] is Map<String, dynamic>
          ? Marche.fromJson(json['marche'] as Map<String, dynamic>)
          : null,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)?.toLocal()
          : null,
      signalements: json['signalements'] is List
          ? (json['signalements'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ReleveSignalement.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}
