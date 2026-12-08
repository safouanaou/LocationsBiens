-- Vérifications non destructives, erreurs d'assertion via SIGNAL.
USE LocationsBiens;
DELIMITER $$
CREATE PROCEDURE test_locationsbiens_smoke()
BEGIN
 IF (SELECT COUNT(*) FROM proprietaire)<10 OR (SELECT COUNT(*) FROM bien)<10
 OR (SELECT COUNT(*) FROM locataire)<10 OR (SELECT COUNT(*) FROM location)<10 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Minimum 10 lignes par table non atteint';
 END IF;
 IF (SELECT COUNT(*) FROM information_schema.REFERENTIAL_CONSTRAINTS
 WHERE CONSTRAINT_SCHEMA=DATABASE() AND DELETE_RULE='CASCADE') <> 2 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Deux FK cascade attendues';
 END IF;
 IF EXISTS(SELECT 1 FROM bien b LEFT JOIN proprietaire p
 ON p.id_proprietaire=b.proprietaire_id WHERE p.id_proprietaire IS NULL)
 OR EXISTS(SELECT 1 FROM location l LEFT JOIN bien b
 ON b.id_bien=l.bien_id WHERE b.id_bien IS NULL) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Orphelins détectés';
 END IF;
 SELECT 'PASS DB-01/02/03/16' AS resultat;
END$$
DELIMITER ;
CALL test_locationsbiens_smoke();
DROP PROCEDURE test_locationsbiens_smoke;
SELECT 'proprietaire' AS table_name,COUNT(*) AS n FROM proprietaire
UNION ALL SELECT 'bien',COUNT(*) FROM bien
UNION ALL SELECT 'locataire',COUNT(*) FROM locataire
UNION ALL SELECT 'location',COUNT(*) FROM location;
SELECT AVG(prix) AS prix_moyen FROM bien;
SHOW CREATE TABLE bien;
SHOW CREATE TABLE location;
SHOW CREATE PROCEDURE sp_ajuster_prix_bien;
