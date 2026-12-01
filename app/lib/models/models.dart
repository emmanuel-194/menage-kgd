import 'package:flutter/material.dart';

import '../core/theme.dart';

typedef Json = Map<String, dynamic>;

double _d(dynamic v) => v is num ? v.toDouble() : (v == null ? 0 : double.tryParse('$v') ?? 0);
double? _dn(dynamic v) => v == null ? null : _d(v);
List<Json> _list(dynamic v) => v is List ? v.cast<Json>() : <Json>[];

class AppUser {
  AppUser({required this.id, required this.email, required this.role, required this.nomComplet, this.employeId, this.clientId});
  final String id, email, role, nomComplet;
  final String? employeId, clientId;
  bool get isAdmin => role == 'admin';
  bool get isEmploye => role == 'employe';
  bool get isClient => role == 'client';

  factory AppUser.fromJson(Json j) => AppUser(
        id: j['id'], email: j['email'], role: j['role'], nomComplet: j['nomComplet'] ?? j['email'],
        employeId: j['employeId'], clientId: j['clientId']);
}

class Grille {
  Grille(this.tauxHoraire, this.minimum);
  final double tauxHoraire, minimum;
}

class ServiceItem {
  ServiceItem({required this.id, required this.libelle, required this.description, required this.type, required this.idCollect});
  final String id, libelle, description, type, idCollect;
  factory ServiceItem.fromJson(Json j) => ServiceItem(
      id: j['id'], libelle: j['libelle'], description: j['description'] ?? '', type: j['type'], idCollect: j['idCollect']);
}

class CollectionItem {
  CollectionItem({required this.id, required this.nom, required this.description, required this.couleur, required this.couleurHex, this.grille, required this.services});
  final String id, nom, description, couleurHex;
  final Color couleur;
  final Grille? grille;
  final List<ServiceItem> services;
  factory CollectionItem.fromJson(Json j) {
    final g = j['grille'];
    return CollectionItem(
      id: j['id'], nom: j['nom'], description: j['description'] ?? '', couleur: hexColor(j['couleur']), couleurHex: (j['couleur'] as String).toUpperCase(),
      grille: g is Map ? Grille(_d(g['tauxHoraire']), _d(g['minimum'])) : null,
      services: _list(j['services']).map(ServiceItem.fromJson).toList(),
    );
  }
}

class ClientItem {
  ClientItem({required this.id, required this.nom, required this.prenom, required this.telephone, this.email,
      required this.adresse, this.instructions, required this.type, required this.statut, this.notes,
      this.aUnCompte = false, this.demandes = const [], this.nbInterventions, this.noteMoyenne});
  final String id, nom, prenom, telephone, adresse, type, statut;
  final String? email, instructions, notes;
  final bool aUnCompte;
  final List<Json> demandes;
  final int? nbInterventions;
  final double? noteMoyenne;
  String get nomComplet => '$prenom $nom';
  factory ClientItem.fromJson(Json j) => ClientItem(
        id: j['id'], nom: j['nom'], prenom: j['prenom'], telephone: j['telephone'], email: j['email'],
        adresse: j['adresse'], instructions: j['instructions'], type: j['type'], statut: j['statut'], notes: j['notes'],
        aUnCompte: j['aUnCompte'] == true, demandes: _list(j['demandes']),
        nbInterventions: j['nbInterventions'] is num ? (j['nbInterventions'] as num).toInt() : null,
        noteMoyenne: _dn(j['noteMoyenne']),
      );
}

class EmployeeItem {
  EmployeeItem({required this.id, required this.nom, required this.prenom, required this.telephone, required this.email,
      required this.etat, required this.type, required this.idServ, required this.service, required this.collection, required this.couleur,
      this.compteStatut});
  final String id, nom, prenom, telephone, email, etat, type, idServ, service, collection;
  final Color couleur;
  final String? compteStatut;
  String get nomComplet => '$prenom $nom';
  bool get actif => etat == 'Actif';
  factory EmployeeItem.fromJson(Json j) => EmployeeItem(
        id: j['id'], nom: j['nom'], prenom: j['prenom'], telephone: j['telephone'], email: j['email'], etat: j['etat'],
        type: j['type'], idServ: j['idServ'], service: j['service'], collection: j['collection'],
        couleur: hexColor(j['couleur']), compteStatut: j['compteStatut']);
}

class EmpRef {
  EmpRef(this.id, this.nom, this.prenom, this.telephone);
  final String id, nom, prenom;
  final String? telephone;
  String get nomComplet => '$prenom $nom';
  factory EmpRef.fromJson(Json j) => EmpRef(j['id'], j['nom'], j['prenom'], j['telephone']);
}

class DemandeItem {
  DemandeItem({required this.ref, required this.date, required this.frequence, required this.statut, this.description,
      this.motifRejet, this.collectionId, this.collection, this.couleur, required this.clientId, required this.clientNom,
      required this.clientPrenom, this.clientTelephone, this.clientAdresse, this.clientType, this.montantEstime, this.montantFinal,
      this.nbInterventions = 0, this.estimations = const [], this.interventions = const []});
  final String ref, date, frequence, statut, clientId, clientNom, clientPrenom;
  final String? description, motifRejet, collectionId, collection, clientTelephone, clientAdresse, clientType;
  final Color? couleur;
  final double? montantEstime, montantFinal;
  final int nbInterventions;
  final List<Json> estimations, interventions;
  String get clientComplet => '$clientPrenom $clientNom';
  factory DemandeItem.fromJson(Json j) => DemandeItem(
        ref: j['ref'], date: j['date'], frequence: j['frequence'], statut: j['statut'], description: j['description'],
        motifRejet: j['motifRejet'], collectionId: j['collectionId'], collection: j['collection'],
        couleur: j['couleur'] == null ? null : hexColor(j['couleur']), clientId: j['clientId'], clientNom: j['clientNom'],
        clientPrenom: j['clientPrenom'], clientTelephone: j['clientTelephone'], clientAdresse: j['clientAdresse'],
        clientType: j['clientType'], montantEstime: _dn(j['montantEstime']), montantFinal: _dn(j['montantFinal']),
        nbInterventions: j['nbInterventions'] is num ? (j['nbInterventions'] as num).toInt() : 0,
        estimations: _list(j['estimations']), interventions: _list(j['interventions']),
      );
}

class NoteItem {
  NoteItem({required this.id, required this.type, required this.contenu, this.note, required this.date, required this.auteur});
  final String id, type, contenu, date, auteur;
  final int? note;
  factory NoteItem.fromJson(Json j) => NoteItem(
      id: j['id'], type: j['type'], contenu: j['contenu'] ?? '', note: (j['note'] as num?)?.toInt(),
      date: j['date'] ?? '', auteur: j['auteur'] ?? '');
}

class InterventionItem {
  InterventionItem({required this.id, required this.refDem, required this.date, required this.heure, required this.duree,
      required this.adresse, this.consignes, required this.statut, this.debutReel, this.finReel, required this.serviceId,
      required this.service, required this.collectionId, required this.collection, required this.couleur,
      required this.clientNom, required this.clientPrenom, this.clientTelephone, this.clientAdresse, this.clientInstructions,
      this.satisfaction, this.employes = const [], this.notes = const [], this.historique = const []});
  final String id, refDem, date, heure, adresse, statut, serviceId, service, collectionId, collection, clientNom, clientPrenom;
  final double duree;
  final String? consignes, debutReel, finReel, clientTelephone, clientAdresse, clientInstructions;
  final Color couleur;
  final int? satisfaction;
  final List<EmpRef> employes;
  final List<NoteItem> notes;
  final List<Json> historique;

  String get clientComplet => '$clientPrenom $clientNom';
  String get fin => endTimeOf(heure, duree);
  bool get modifiable => statut == 'À confirmer' || statut == 'Confirmée';

  static String endTimeOf(String heure, double duree) {
    final p = heure.split(':').map(int.parse).toList();
    final total = p[0] * 60 + p[1] + (duree * 60).round();
    return '${((total ~/ 60) % 24).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  factory InterventionItem.fromJson(Json j) => InterventionItem(
        id: j['id'], refDem: j['refDem'], date: j['date'], heure: j['heure'], duree: _d(j['duree']), adresse: j['adresse'],
        consignes: j['consignes'], statut: j['statut'], debutReel: j['debutReel'], finReel: j['finReel'],
        serviceId: j['serviceId'], service: j['service'], collectionId: j['collectionId'], collection: j['collection'],
        couleur: hexColor(j['couleur']), clientNom: j['clientNom'], clientPrenom: j['clientPrenom'],
        clientTelephone: j['clientTelephone'], clientAdresse: j['clientAdresse'], clientInstructions: j['clientInstructions'],
        satisfaction: (j['satisfaction'] as num?)?.toInt(),
        employes: _list(j['employes']).map(EmpRef.fromJson).toList(),
        notes: _list(j['notes']).map(NoteItem.fromJson).toList(),
        historique: _list(j['historique']),
      );
}

class Disponibilite {
  Disponibilite(this.id, this.jour, this.debut, this.fin);
  final String id, jour, debut, fin;
  factory Disponibilite.fromJson(Json j) => Disponibilite(j['id'], j['jour'], j['debut'], j['fin']);
}
