-- Installation sur base NEUVE uniquement : échoue si elle existe, sans suppression.
CREATE DATABASE LocationsBiens CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE LocationsBiens;
SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';
CREATE TABLE proprietaire (
 id_proprietaire INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 nom VARCHAR(100) NOT NULL,
 prenom VARCHAR(100) NULL,
 domicile VARCHAR(255) NOT NULL,
 CONSTRAINT ck_owner_nom CHECK (CHAR_LENGTH(TRIM(nom)) > 0),
 CONSTRAINT ck_owner_domicile CHECK (CHAR_LENGTH(TRIM(domicile)) > 0)
) ENGINE=InnoDB;
CREATE TABLE locataire (
 id_locataire INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 nom VARCHAR(100) NOT NULL,
 prenom VARCHAR(100) NULL,
 CONSTRAINT ck_tenant_nom CHECK (CHAR_LENGTH(TRIM(nom)) > 0)
) ENGINE=InnoDB;
CREATE TABLE bien (
 id_bien INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 proprietaire_id INT UNSIGNED NOT NULL,
 genre ENUM('maison','appartement') NOT NULL,
 commune VARCHAR(100) NOT NULL,
 prix DECIMAL(12,2) NOT NULL,
 superficie DECIMAL(10,2) NOT NULL,
 disponible TINYINT(1) NOT NULL DEFAULT 1,
 INDEX idx_bien_commune (commune),
 CONSTRAINT fk_bien_proprietaire FOREIGN KEY (proprietaire_id)
  REFERENCES proprietaire(id_proprietaire) ON DELETE CASCADE ON UPDATE CASCADE,
 CONSTRAINT ck_bien_genre CHECK (genre IN ('maison','appartement')),
 CONSTRAINT ck_bien_commune CHECK (CHAR_LENGTH(TRIM(commune)) > 0),
 CONSTRAINT ck_bien_prix CHECK (prix >= 0),
 CONSTRAINT ck_bien_surface CHECK (superficie > 0),
 CONSTRAINT ck_bien_disponible CHECK (disponible IN (0,1))
) ENGINE=InnoDB;
CREATE TABLE location (
 id_location INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 bien_id INT UNSIGNED NOT NULL,
 locataire_id INT UNSIGNED NOT NULL,
 date_debut DATE NOT NULL,
 date_fin DATE NULL,
 CONSTRAINT fk_location_bien FOREIGN KEY (bien_id)
  REFERENCES bien(id_bien) ON DELETE CASCADE ON UPDATE CASCADE,
 CONSTRAINT fk_location_locataire FOREIGN KEY (locataire_id)
  REFERENCES locataire(id_locataire) ON DELETE RESTRICT ON UPDATE CASCADE,
 CONSTRAINT ck_location_dates CHECK (date_fin IS NULL OR date_fin >= date_debut)
) ENGINE=InnoDB;
