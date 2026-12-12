import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'api_client.dart';

/// Fonction qui remet le fichier à l'utilisateur (partage Android, ou
/// téléchargement dans le navigateur sur le web). Remplaçable en test.
typedef RemettreFichier = Future<void> Function(
  Uint8List octets,
  String nomFichier,
);

/// Export CSV de tous les relevés (réservé aux administrateurs).
class ExportService {
  ExportService._();

  /// Moyen de remise du fichier : la feuille de partage du système par
  /// défaut (Enregistrer dans Drive, envoyer par WhatsApp, e-mail…).
  static RemettreFichier remettre = _partager;

  /// Nom du fichier, horodaté pour ne jamais écraser un export précédent.
  static String nomFichier(DateTime instant) {
    String deux(int n) => n.toString().padLeft(2, '0');
    return 'releves_prix_${instant.year}-${deux(instant.month)}-'
        '${deux(instant.day)}_${deux(instant.hour)}${deux(instant.minute)}.csv';
  }

  /// Télécharge l'export depuis l'API puis le remet à l'utilisateur.
  /// Renvoie le nom du fichier produit.
  static Future<String> exporterReleves({DateTime? maintenant}) async {
    final octets = await ApiClient.instance.telecharger('/releves/export');
    final nom = nomFichier(maintenant ?? DateTime.now());
    await remettre(octets, nom);
    return nom;
  }

  static Future<void> _partager(Uint8List octets, String nomFichier) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(octets, mimeType: 'text/csv', name: nomFichier)],
        fileNameOverrides: [nomFichier],
        subject: 'Export des relevés de prix MarketScope',
        title: 'Exporter les relevés',
      ),
    );
  }
}
