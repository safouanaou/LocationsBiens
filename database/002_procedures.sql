USE LocationsBiens;
SET NAMES utf8mb4;
-- Migration de routine explicite, aucune suppression de données.
DROP PROCEDURE IF EXISTS sp_ajuster_prix_bien;
DELIMITER $$
CREATE PROCEDURE sp_ajuster_prix_bien(
 IN p_bien_id INT UNSIGNED,
 IN p_augmentation DECIMAL(7,2),
 IN p_diminution DECIMAL(7,2)
)
SQL SECURITY INVOKER
MODIFIES SQL DATA
BEGIN
 DECLARE v_prix DECIMAL(12,2);
 DECLARE v_nouveau DECIMAL(20,2);
 DECLARE v_absent BOOLEAN DEFAULT FALSE;
 DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_absent = TRUE;
 IF p_bien_id IS NULL OR p_bien_id = 0
 OR p_augmentation IS NULL OR p_diminution IS NULL
 OR p_augmentation < 0 OR p_diminution < 0 OR p_diminution > 100
 OR (p_augmentation > 0 AND p_diminution > 0)
 OR (p_augmentation = 0 AND p_diminution = 0) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Identifiant ou pourcentages invalides';
 END IF;
 -- Verrou sur la ligne jusqu'au COMMIT/ROLLBACK de l'appelant : pas de prix périmé.
 SELECT prix INTO v_prix FROM bien WHERE id_bien = p_bien_id FOR UPDATE;
 IF v_absent THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bien introuvable';
 END IF;
 SET v_nouveau = ROUND(v_prix * (1 + (p_augmentation - p_diminution) / 100), 2);
 IF v_nouveau > 9999999999.99 OR v_nouveau < 0 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Prix hors limites';
 END IF;
 UPDATE bien SET prix = v_nouveau WHERE id_bien = p_bien_id;
 -- Aucun COMMIT ici : la transaction appartient à l'application.
END$$
DELIMITER ;
