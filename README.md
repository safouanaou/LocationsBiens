# LocationsBiens

Application de bureau développée en **Lazarus / Object Pascal** avec **MySQL / MariaDB** dans le cadre du travail de fin de module *Projet de Développement SGBD* (ICC — Bachelier en Informatique de Gestion, 2026–2027).

## Présentation

`LocationsBiens` gère les propriétaires, les biens immobiliers (`maison` ou `appartement`), les locataires et les locations à travers quatre tables relationnelles (`proprietaire`, `bien`, `locataire`, `location`) et deux interfaces graphiques :

- **Interface 1 — Propriétaires et recherche :** affichage de tous les propriétaires, ajout/modification/suppression persistés sur le serveur (champs latéraux et navigateur), suppression physique en cascade des biens et locations associés au propriétaire supprimé, indicateur de connexion (`Non-connecté` → `Connecté`) et recherche multicritère combinée sur propriétaires et biens (`nom`, `domicile`, `commune`, `prix`, `superficie`).
- **Interface 2 — Biens et prix :** affichage et édition des biens via la barre de navigation, filtre dynamique par commune généré automatiquement (`SELECT DISTINCT commune` + `(Toutes)`), bouton **Afficher** pour les détails du bien sélectionné, prix moyen global (`AVG(prix)`) sur l’ensemble de la table et modification du prix en pourcentage via la procédure stockée serveur `sp_ajuster_prix_bien`.

## Structure du dépôt

- `app/` : projet Lazarus (`LocationsBiens.lpi`, `LocationsBiens.lpr`), formulaires (`uOwnersForm`, `uPropertiesForm`), module de données (`uDataModule`), session SQLDB (`uDbSession`) et validations (`uValidation`).
- `database/` : scripts SQL d’installation (`001_schema.sql`, `002_procedures.sql`, `003_seed.sql`, `004_smoke_tests.sql`).
- `config.example.ini` : modèle de configuration de connexion (sans mot de passe).
- `tests/` : programmes de test SQLDB, de validation et d’intégration SQL.

## Exécution sous Windows (64 bits)

### 1. Prérequis

- **Lazarus 2.0.6 / FPC 3.0.4 (Win64)**
- **XAMPP 8.0.28** (ou **8.0.1**) avec le service **MySQL / MariaDB** démarré
- La bibliothèque cliente 64 bits **`libmysql.dll`** (MySQL 5.6 Win64) fournie pour le cours

### 2. Installer la base de données

Ouvrir une invite de commandes (`cmd.exe`) à la racine du projet et exécuter les scripts SQL dans l’ordre (avec le client MySQL de XAMPP) :

```bat
C:\xampp\mysql\bin\mysql.exe -h 127.0.0.1 -P 3306 -u root -p < database\001_schema.sql
C:\xampp\mysql\bin\mysql.exe -h 127.0.0.1 -P 3306 -u root -p < database\002_procedures.sql
C:\xampp\mysql\bin\mysql.exe -h 127.0.0.1 -P 3306 -u root -p < database\003_seed.sql
C:\xampp\mysql\bin\mysql.exe -h 127.0.0.1 -P 3306 -u root -p < database\004_smoke_tests.sql
```

Créer ensuite un compte applicatif limité dans la console MySQL / phpMyAdmin (remplacer le mot de passe par un secret local) :

```sql
CREATE USER 'locationsbiens_user'@'localhost' IDENTIFIED BY 'VOTRE_MOT_DE_PASSE';
CREATE USER 'locationsbiens_user'@'127.0.0.1' IDENTIFIED BY 'VOTRE_MOT_DE_PASSE';
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON LocationsBiens.* TO 'locationsbiens_user'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON LocationsBiens.* TO 'locationsbiens_user'@'127.0.0.1';
```

### 3. Préparer la configuration et la DLL

L’exécutable Windows est généré dans `runtime\x86_64-win64\`. Dans ce dossier :

1. Placer la DLL 64 bits `libmysql.dll` à côté du futur `LocationsBiens.exe`.
2. Copier `config.example.ini` vers `runtime\x86_64-win64\config.ini` et compléter vos paramètres :

```ini
[database]
host=127.0.0.1
port=3306
name=LocationsBiens
user=locationsbiens_user
password=VOTRE_MOT_DE_PASSE
```

> Ne jamais publier `config.ini` (ce fichier est ignoré par Git).

### 4. Compiler et lancer l’application

- **Depuis Lazarus :** ouvrir `app\LocationsBiens.lpi`, puis lancer **Exécuter (`F9`)** (ou *Construire* puis lancer `runtime\x86_64-win64\LocationsBiens.exe`).
- **Depuis la ligne de commande :**

```bat
lazbuild --cpu=x86_64 --os=win64 --ws=win32 app\LocationsBiens.lpi
runtime\x86_64-win64\LocationsBiens.exe
```

Une fois la fenêtre ouverte, cliquer sur **Connexion** : le statut passe de `Non-connecté` à `Connecté` après vérification de la base `LocationsBiens`. Le bouton **Interface 2 — Biens** ouvre le second écran.
