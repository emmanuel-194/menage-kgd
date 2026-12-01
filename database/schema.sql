-- ============================================================================
--  Ménage KGD — Schéma MySQL 8 (Modèle Physique des Données)
--  14 tables, moteur InnoDB, utf8mb4 (lettres accentuées).
--  Les tables sont créées dans l'ordre : une table référencée par une clé
--  étrangère est toujours créée avant celle qui la référence.
--
--  Écarts par rapport au MPD du mémoire (voir docs/ECARTS_MEMOIRE.md) :
--   * dates / heures en vrais types DATE, TIME, DATETIME (au lieu de AN)
--   * DEMANDE      + DescDem, IdCollect (collection choisie), MotifRejet
--   * NOTE         + NoteSatisf (1 à 5)
--   * ESTIMATION   + DateEstim (la dernière estimation fait foi)
--   * COLLECTION.GrilleCollect contient un petit JSON {"tauxHoraire":..,"minimum":..}
-- ============================================================================

CREATE DATABASE IF NOT EXISTS menage_kgd
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE menage_kgd;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS HISTOSTATUT, NOTE, AFFECTER, INTERVENTION, RENDEZVOUS, ESTIMATION,
  DEMANDE, DISPONIBILITE, EMPLOYE, SERVICE, COLLECTION, CLIENT, COMPTE_UTILISATEUR, ROLE;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE ROLE (
  IdRole      CHAR(36)     NOT NULL,
  LibelRole   VARCHAR(30)  NOT NULL,
  DescRole    VARCHAR(255) NOT NULL,
  PRIMARY KEY (IdRole),
  UNIQUE KEY uq_role_libel (LibelRole)
) ENGINE=InnoDB;

CREATE TABLE COMPTE_UTILISATEUR (
  IdCmptUtil     CHAR(36)     NOT NULL,
  EmailCmptUtil  VARCHAR(180) NOT NULL,
  MdpCmptUtil    VARCHAR(255) NOT NULL,            -- hachage bcrypt, jamais en clair
  StatutCmptUtil VARCHAR(15)  NOT NULL DEFAULT 'Actif',
  IdRole         CHAR(36)     NOT NULL,
  PRIMARY KEY (IdCmptUtil),
  UNIQUE KEY uq_compte_email (EmailCmptUtil),
  KEY idx_compte_role (IdRole),
  CONSTRAINT fk_compte_role FOREIGN KEY (IdRole) REFERENCES ROLE (IdRole),
  CONSTRAINT ck_compte_statut CHECK (StatutCmptUtil IN ('Actif','Inactif'))
) ENGINE=InnoDB;

CREATE TABLE CLIENT (
  IdCli       CHAR(36)     NOT NULL,
  NomCli      VARCHAR(100) NOT NULL,
  PrenCli     VARCHAR(100) NOT NULL,
  TelCli      VARCHAR(20)  NOT NULL,
  EmailCli    VARCHAR(180) NULL,
  AdresCli    VARCHAR(255) NOT NULL,
  InstCli     VARCHAR(255) NULL,
  TypeCli     VARCHAR(30)  NOT NULL DEFAULT 'Résidentiel',
  StatutCli   VARCHAR(15)  NOT NULL DEFAULT 'Actif',
  NotesCli    VARCHAR(255) NULL,                   -- notes internes (jamais exposées au client)
  IdCmptUtil  CHAR(36)     NULL,                   -- facultatif et unique (1-1)
  PRIMARY KEY (IdCli),
  UNIQUE KEY uq_client_compte (IdCmptUtil),
  KEY idx_client_nom (NomCli, PrenCli),
  CONSTRAINT fk_client_compte FOREIGN KEY (IdCmptUtil) REFERENCES COMPTE_UTILISATEUR (IdCmptUtil),
  CONSTRAINT ck_client_type   CHECK (TypeCli IN ('Résidentiel','Commercial')),
  CONSTRAINT ck_client_statut CHECK (StatutCli IN ('Actif','Inactif'))
) ENGINE=InnoDB;

CREATE TABLE COLLECTION (
  IdCollect      CHAR(36)     NOT NULL,
  NomCollect     VARCHAR(50)  NOT NULL,
  GrilleCollect  VARCHAR(255) NOT NULL,            -- JSON : {"tauxHoraire":38,"minimum":90}
  DescCollect    VARCHAR(255) NOT NULL,
  CouleurCollect CHAR(7)      NOT NULL,            -- #RRGGBB
  PRIMARY KEY (IdCollect),
  UNIQUE KEY uq_collection_nom (NomCollect),
  CONSTRAINT ck_collection_couleur CHECK (CouleurCollect REGEXP '^#[0-9A-Fa-f]{6}$')
) ENGINE=InnoDB;

CREATE TABLE SERVICE (
  IdServ     CHAR(36)     NOT NULL,
  LibelServ  VARCHAR(100) NOT NULL,
  DescServ   VARCHAR(255) NOT NULL,
  TypeServ   VARCHAR(30)  NOT NULL,
  IdCollect  CHAR(36)     NOT NULL,
  PRIMARY KEY (IdServ),
  KEY idx_service_collection (IdCollect),
  CONSTRAINT fk_service_collection FOREIGN KEY (IdCollect) REFERENCES COLLECTION (IdCollect),
  CONSTRAINT ck_service_type CHECK (TypeServ IN ('Résidentiel','Commercial'))
) ENGINE=InnoDB;

CREATE TABLE EMPLOYE (
  IdEmp       CHAR(36)     NOT NULL,
  NomEmp      VARCHAR(100) NOT NULL,
  PrenEmp     VARCHAR(100) NOT NULL,
  TelEmp      VARCHAR(20)  NOT NULL,
  EmailEmp    VARCHAR(180) NOT NULL,
  EtatEmp     VARCHAR(30)  NOT NULL DEFAULT 'Actif',
  TypeEmp     VARCHAR(30)  NOT NULL DEFAULT 'Agent d''entretien',
  IdCmptUtil  CHAR(36)     NOT NULL,               -- obligatoire et unique (1-1)
  IdServ      CHAR(36)     NOT NULL,
  PRIMARY KEY (IdEmp),
  UNIQUE KEY uq_employe_compte (IdCmptUtil),
  KEY idx_employe_service (IdServ),
  CONSTRAINT fk_employe_compte  FOREIGN KEY (IdCmptUtil) REFERENCES COMPTE_UTILISATEUR (IdCmptUtil),
  CONSTRAINT fk_employe_service FOREIGN KEY (IdServ)      REFERENCES SERVICE (IdServ),
  CONSTRAINT ck_employe_etat CHECK (EtatEmp IN ('Actif','En congé','Absent'))
) ENGINE=InnoDB;

CREATE TABLE DISPONIBILITE (
  IdDispo        CHAR(36) NOT NULL,
  JourDispo      DATE     NOT NULL,
  HeureDebDispo  TIME     NOT NULL,
  HeureFinDispo  TIME     NOT NULL,
  IdEmp          CHAR(36) NOT NULL,
  PRIMARY KEY (IdDispo),
  KEY idx_dispo_emp_jour (IdEmp, JourDispo),
  CONSTRAINT fk_dispo_employe FOREIGN KEY (IdEmp) REFERENCES EMPLOYE (IdEmp) ON DELETE CASCADE,
  CONSTRAINT ck_dispo_heures CHECK (HeureFinDispo > HeureDebDispo)
) ENGINE=InnoDB;

CREATE TABLE DEMANDE (
  RefDem      VARCHAR(15)  NOT NULL,               -- ex. DEM-2026-0001
  DateDem     DATE         NOT NULL,
  FreqDem     VARCHAR(50)  NOT NULL,
  StatDem     VARCHAR(30)  NOT NULL DEFAULT 'Reçue',
  DescDem     VARCHAR(500) NULL,                   -- ajout : besoin décrit par le client
  IdCollect   CHAR(36)     NULL,                   -- ajout : collection choisie à l'analyse
  MotifRejet  VARCHAR(255) NULL,                   -- ajout : motif communiqué au client
  IdCli       CHAR(36)     NOT NULL,
  PRIMARY KEY (RefDem),
  KEY idx_demande_client (IdCli),
  KEY idx_demande_statut (StatDem, DateDem),
  KEY idx_demande_collection (IdCollect),
  CONSTRAINT fk_demande_client     FOREIGN KEY (IdCli)     REFERENCES CLIENT (IdCli),
  CONSTRAINT fk_demande_collection FOREIGN KEY (IdCollect) REFERENCES COLLECTION (IdCollect),
  CONSTRAINT ck_demande_statut CHECK (StatDem IN ('Reçue','Rejetée','Proposée','Acceptée','Refusée'))
) ENGINE=InnoDB;

CREATE TABLE ESTIMATION (
  IdEstim        CHAR(36)      NOT NULL,
  TypePropriete  VARCHAR(30)   NOT NULL,
  Superficie     DECIMAL(6,0)  NOT NULL,           -- en m²
  NbPieces       TINYINT       NOT NULL,
  NbSallesBain   TINYINT       NOT NULL,
  EtatGeneral    VARCHAR(30)   NOT NULL,
  BesoinsPart    VARCHAR(255)  NULL,
  ComplexServ    VARCHAR(30)   NOT NULL,
  DateEstim      DATETIME(3)   NOT NULL DEFAULT CURRENT_TIMESTAMP(3),  -- ajout : ordre chronologique
  MontantEstime  DECIMAL(10,2) NOT NULL,           -- préliminaire, non définitif
  MontantFinal   DECIMAL(10,2) NULL,               -- tarif validé par la direction
  RefDem         VARCHAR(15)   NOT NULL,
  PRIMARY KEY (IdEstim),
  KEY idx_estimation_demande (RefDem),
  CONSTRAINT fk_estimation_demande FOREIGN KEY (RefDem) REFERENCES DEMANDE (RefDem),
  CONSTRAINT ck_estimation_montants CHECK (MontantEstime >= 0 AND (MontantFinal IS NULL OR MontantFinal >= 0))
) ENGINE=InnoDB;

CREATE TABLE RENDEZVOUS (
  IdRdv      CHAR(36)     NOT NULL,
  DateRdv    DATE         NOT NULL,
  HeureRdv   TIME         NOT NULL,
  DureeRdv   DECIMAL(4,2) NOT NULL,
  MotifRdv   VARCHAR(255) NOT NULL,
  StatutRdv  VARCHAR(30)  NOT NULL DEFAULT 'À confirmer',
  RefDem     VARCHAR(15)  NOT NULL,
  PRIMARY KEY (IdRdv),
  KEY idx_rdv_date (DateRdv, HeureRdv),
  KEY idx_rdv_demande (RefDem),
  CONSTRAINT fk_rdv_demande FOREIGN KEY (RefDem) REFERENCES DEMANDE (RefDem),
  CONSTRAINT ck_rdv_statut CHECK (StatutRdv IN ('À confirmer','Confirmé','Annulé')),
  CONSTRAINT ck_rdv_duree  CHECK (DureeRdv > 0)
) ENGINE=InnoDB;

CREATE TABLE INTERVENTION (
  IdInter         CHAR(36)     NOT NULL,
  AdrInter        VARCHAR(255) NOT NULL,
  ConsInter       VARCHAR(255) NULL,
  StatInter       VARCHAR(30)  NOT NULL DEFAULT 'À confirmer',
  DurInter        DECIMAL(4,2) NOT NULL,
  HeurInter       TIME         NOT NULL,
  DateInter       DATE         NOT NULL,
  HeureDebutReel  TIME         NULL,
  HeureFinReel    TIME         NULL,
  RefDem          VARCHAR(15)  NOT NULL,
  IdServ          CHAR(36)     NOT NULL,
  PRIMARY KEY (IdInter),
  KEY idx_inter_date (DateInter, HeurInter),       -- planning
  KEY idx_inter_statut (StatInter),
  KEY idx_inter_demande (RefDem),
  KEY idx_inter_service (IdServ),
  CONSTRAINT fk_inter_demande FOREIGN KEY (RefDem) REFERENCES DEMANDE (RefDem),
  CONSTRAINT fk_inter_service FOREIGN KEY (IdServ) REFERENCES SERVICE (IdServ),
  CONSTRAINT ck_inter_statut CHECK (StatInter IN ('À confirmer','Confirmée','En cours','Terminée','Annulée')),
  CONSTRAINT ck_inter_duree  CHECK (DurInter > 0)
) ENGINE=InnoDB;

CREATE TABLE AFFECTER (
  IdEmp    CHAR(36) NOT NULL,
  IdInter  CHAR(36) NOT NULL,
  PRIMARY KEY (IdEmp, IdInter),
  KEY idx_affecter_inter (IdInter),
  CONSTRAINT fk_affecter_employe FOREIGN KEY (IdEmp)   REFERENCES EMPLOYE (IdEmp),
  CONSTRAINT fk_affecter_inter   FOREIGN KEY (IdInter) REFERENCES INTERVENTION (IdInter) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE NOTE (
  IdNote       CHAR(36)     NOT NULL,
  ContenuNote  VARCHAR(255) NOT NULL,
  DateNote     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  TypeNote     VARCHAR(20)  NOT NULL,
  NoteSatisf   TINYINT      NULL,                  -- ajout : 1 à 5, type « Satisfaction » seulement
  IdInter      CHAR(36)     NOT NULL,
  IdCmptUtil   CHAR(36)     NOT NULL,
  PRIMARY KEY (IdNote),
  KEY idx_note_inter (IdInter, DateNote),
  KEY idx_note_compte (IdCmptUtil),
  CONSTRAINT fk_note_inter  FOREIGN KEY (IdInter)    REFERENCES INTERVENTION (IdInter) ON DELETE CASCADE,
  CONSTRAINT fk_note_compte FOREIGN KEY (IdCmptUtil) REFERENCES COMPTE_UTILISATEUR (IdCmptUtil),
  CONSTRAINT ck_note_type   CHECK (TypeNote IN ('Satisfaction','Observation','Note interne')),
  CONSTRAINT ck_note_satisf CHECK (NoteSatisf IS NULL OR NoteSatisf BETWEEN 1 AND 5),
  CONSTRAINT ck_note_coherence CHECK ((TypeNote = 'Satisfaction') = (NoteSatisf IS NOT NULL))
) ENGINE=InnoDB;

CREATE TABLE HISTOSTATUT (
  IdHisto       CHAR(36)    NOT NULL,
  DateHisto     DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  AncienStatut  VARCHAR(30) NULL,                  -- NULL à la création
  NouveauStatut VARCHAR(30) NOT NULL,
  IdInter       CHAR(36)    NOT NULL,
  IdCmptUtil    CHAR(36)    NOT NULL,
  PRIMARY KEY (IdHisto),
  KEY idx_histo_inter (IdInter, DateHisto),
  KEY idx_histo_compte (IdCmptUtil),
  CONSTRAINT fk_histo_inter  FOREIGN KEY (IdInter)    REFERENCES INTERVENTION (IdInter) ON DELETE CASCADE,
  CONSTRAINT fk_histo_compte FOREIGN KEY (IdCmptUtil) REFERENCES COMPTE_UTILISATEUR (IdCmptUtil)
) ENGINE=InnoDB;
