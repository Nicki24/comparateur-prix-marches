import 'produit.dart';
import 'marche.dart';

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

  bool get estSignale => statut == 'signale';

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
    );
  }
}