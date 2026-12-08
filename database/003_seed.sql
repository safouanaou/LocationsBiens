-- Jeu fictif : import UNIQUE sur une base neuve ; PK explicites, doublons rejetés.
USE LocationsBiens;
SET NAMES utf8mb4;
START TRANSACTION;
INSERT INTO proprietaire(id_proprietaire,nom,prenom,domicile) VALUES
(1,'Dupont','Émile','Rue Démo 1, Bruxelles'),
(2,'D''Haene','Zoé','Rue Démo 2, Ixelles'),
(3,'Martin','Léa','Rue Démo 3, Uccle'),
(4,'Bernard','Noé','Rue Démo 4, Schaerbeek'),
(5,'Petit','Emma','Rue Démo 5, Etterbeek'),
(6,'Durand','Louis','Rue Démo 6, Bruxelles'),
(7,'Leroy','Alice','Rue Démo 7, Ixelles'),
(8,'Moreau','Hugo','Rue Démo 8, Uccle'),
(9,'Simon','Jade','Rue Démo 9, Forest'),
(10,'Laurent','Adam','Rue Démo 10, Anderlecht');
INSERT INTO locataire(id_locataire,nom,prenom) VALUES
(1,'Locataire fictif 1','Test'),
(2,'Locataire fictif 2','Test'),
(3,'Locataire fictif 3','Test'),
(4,'Locataire fictif 4','Test'),
(5,'Locataire fictif 5','Test'),
(6,'Locataire fictif 6','Test'),
(7,'Locataire fictif 7','Test'),
(8,'Locataire fictif 8','Test'),
(9,'Locataire fictif 9','Test'),
(10,'Locataire fictif 10','Test');
INSERT INTO bien(id_bien,proprietaire_id,genre,commune,prix,superficie,disponible) VALUES
(1,1,'maison','Bruxelles',1000.00,65.00,1),
(2,2,'appartement','Ixelles',1250.00,70.00,1),
(3,3,'maison','Uccle',1700.00,75.00,1),
(4,4,'appartement','Schaerbeek',900.00,80.00,1),
(5,5,'maison','Etterbeek',1100.00,85.00,1),
(6,6,'appartement','Bruxelles',1300.00,90.00,1),
(7,7,'maison','Ixelles',1400.00,95.00,1),
(8,8,'appartement','Uccle',1800.00,100.00,1),
(9,9,'maison','Forest',950.00,105.00,1),
(10,10,'appartement','Anderlecht',1050.00,110.00,1),
(11,1,'maison','Bruxelles',1500.00,115.00,1),
(12,2,'appartement','Ixelles',1600.00,120.00,1);
INSERT INTO location(id_location,bien_id,locataire_id,date_debut,date_fin) VALUES
(1,1,1,'2026-01-01',NULL),
(2,2,2,'2026-01-01',NULL),
(3,3,3,'2026-01-01',NULL),
(4,4,4,'2026-01-01',NULL),
(5,5,5,'2026-01-01',NULL),
(6,6,6,'2026-01-01',NULL),
(7,7,7,'2026-01-01',NULL),
(8,8,8,'2026-01-01',NULL),
(9,9,9,'2026-01-01',NULL),
(10,10,10,'2026-01-01',NULL),
(11,11,1,'2026-01-01',NULL),
(12,12,2,'2026-01-01',NULL);
COMMIT;
