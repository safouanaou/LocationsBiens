#!/usr/bin/env python3
"""SQL integration only. Use an isolated server already seeded; no DB reset.
Usage: python3 tests/run_sql_tests.py --socket /tmp/locationsbiens-codex.sock
or --defaults-extra-file /absolute/path/admin-test.cnf (credentials never printed).
Fixtures are rolled back. The SQL client closes failed transactions automatically.
"""
import argparse, itertools, subprocess, sys
from decimal import Decimal
ap=argparse.ArgumentParser(); ap.add_argument('--socket'); ap.add_argument('--defaults-extra-file'); ap.add_argument('--client',default='mariadb')
a=ap.parse_args()
cmd=[a.client]
if a.defaults_extra_file: cmd+=['--defaults-extra-file='+a.defaults_extra_file]
else: cmd+=['--no-defaults','--user=root']
if a.socket: cmd+=['--socket='+a.socket]
cmd+=['--batch','--skip-column-names','--default-character-set=utf8mb4','LocationsBiens']
def sql(s, error=None):
 r=subprocess.run(cmd,input="SET SESSION sql_mode='STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';\n"+s,text=True,capture_output=True)
 if error:
  assert r.returncode and error in r.stderr, (error,r.stderr)
 else: assert r.returncode==0,r.stderr
 return r.stdout.strip()
def check(name,s,expected):
 actual=sql(s); assert actual==expected,(name,actual,expected); print('PASS',name)
fixture="""START TRANSACTION;
INSERT INTO proprietaire(id_proprietaire,nom,domicile) VALUES(900001,'Test cascade A','Adresse A'),(900002,'Test cascade B','Adresse B');
INSERT INTO locataire(id_locataire,nom) VALUES(900001,'Test indépendant');
INSERT INTO bien(id_bien,proprietaire_id,genre,commune,prix,superficie) VALUES
(900001,900001,'maison','TEST A',1000,65),(900002,900001,'appartement','TEST A',200,70),
(900003,900002,'maison','TEST B',300,75);
INSERT INTO location(id_location,bien_id,locataire_id,date_debut) VALUES
(900001,900001,900001,'2026-01-01'),(900002,900002,900001,'2026-01-01'),(900003,900003,900001,'2026-01-01');
"""
before=sql('SELECT (SELECT COUNT(*) FROM proprietaire),(SELECT COUNT(*) FROM bien),(SELECT COUNT(*) FROM locataire),(SELECT COUNT(*) FROM location);')
check('DB-03 minimum seed', 'SELECT (SELECT COUNT(*) FROM proprietaire)>=10 AND (SELECT COUNT(*) FROM bien)>=10 AND (SELECT COUNT(*) FROM locataire)>=10 AND (SELECT COUNT(*) FROM location)>=10;', '1')
check('DB-06 owner cascade, unrelated rows and tenants survive',fixture+"DELETE FROM proprietaire WHERE id_proprietaire=900001; SELECT (SELECT COUNT(*) FROM proprietaire WHERE id_proprietaire=900001),(SELECT COUNT(*) FROM bien WHERE proprietaire_id=900001),(SELECT COUNT(*) FROM location WHERE id_location IN (900001,900002)),(SELECT COUNT(*) FROM bien WHERE id_bien=900003),(SELECT COUNT(*) FROM location WHERE id_location=900003),(SELECT COUNT(*) FROM locataire WHERE id_locataire=900001); ROLLBACK;",'0\t0\t0\t1\t1\t1')
check('DB-07 property cascade',fixture+'DELETE FROM bien WHERE id_bien=900001; SELECT COUNT(*) FROM location WHERE bien_id=900001; ROLLBACK;','0')
for name,stmt,err in [
 ('DB-04 FK',"INSERT INTO bien(proprietaire_id,genre,commune,prix,superficie) VALUES(999999,'maison','Test',1,1);",'1452'),
 ('DB-05 enum',"INSERT INTO bien(proprietaire_id,genre,commune,prix,superficie) VALUES(900001,'garage','Test',1,1);",'1265'),
 ('DB-08 restrict','DELETE FROM locataire WHERE id_locataire=900001;','1451'),
 ('DB blank name',"INSERT INTO proprietaire(nom,domicile) VALUES(' ','Test');",'4025'),
 ('DB negative price','UPDATE bien SET prix=-1 WHERE id_bien=900001;','4025'),
 ('DB zero area','UPDATE bien SET superficie=0 WHERE id_bien=900001;','4025'),
 ('DB invalid dates',"UPDATE location SET date_fin='2025-01-01' WHERE id_location=900001;",'4025')]:
 sql(fixture+stmt,error=err); print('PASS',name)
for name,inc,dec,expected in [('DB-09 increase',10,0,'1100.00'),('DB-10 decrease',0,15,'850.00'),('DB reduction 100%',0,100,'0.00'),('DB fractional increase',0.01,0,'1000.10')]:
 check(name,fixture+f'CALL sp_ajuster_prix_bien(900001,{inc},{dec}); SELECT prix FROM bien WHERE id_bien=900001; ROLLBACK;',expected)
for name,id,inc,dec in [('DB-11 dual',900001,10,5),('DB-12 zero',900001,0,0),('DB-13 negative',900001,-1,0),('DB-13 >100',900001,0,101),('DB-14 unknown',999999,10,0),('DB null',900001,'NULL',0),('DB id zero',0,10,0)]:
 sql(fixture+f'CALL sp_ajuster_prix_bien({id},{inc},{dec});',error='1644'); print('PASS',name)
check('DB-15 known AVG',fixture+'UPDATE bien SET prix=100 WHERE id_bien=900001; SELECT AVG(prix) FROM bien WHERE id_bien IN (900001,900002,900003); ROLLBACK;','200.000000')
check('DB AVG empty', 'START TRANSACTION; DELETE FROM bien; SELECT AVG(prix) IS NULL FROM bien; ROLLBACK;','1')
check('DB-17 accents apostrophe',fixture+"UPDATE proprietaire SET nom='Émile D''Haene' WHERE id_proprietaire=900001; SELECT nom FROM proprietaire WHERE id_proprietaire=900001; ROLLBACK;","Émile D'Haene")
check('DB rounding',fixture+'UPDATE bien SET prix=0.05 WHERE id_bien=900001; CALL sp_ajuster_prix_bien(900001,10,0); SELECT prix FROM bien WHERE id_bien=900001; ROLLBACK;','0.06')
sql(fixture+'UPDATE bien SET prix=9999999999.99 WHERE id_bien=900001; CALL sp_ajuster_prix_bien(900001,10,0);',error='1644'); print('PASS DB overflow rejected')
# A no-op at price zero is accepted if percentages themselves are meaningful.
check('DB zero-price direction',fixture+'UPDATE bien SET prix=0 WHERE id_bien=900001; CALL sp_ajuster_prix_bien(900001,10,0); SELECT prix FROM bien WHERE id_bien=900001; ROLLBACK;','0.00')
# Truth table for SQL semantics. This does not claim that SQLDB UI binding ran.
rows=[r.split('\t') for r in sql('SELECT p.nom,p.domicile,b.commune,b.prix,b.superficie,b.id_bien FROM proprietaire p JOIN bien b ON b.proprietaire_id=p.id_proprietaire ORDER BY b.id_bien;').splitlines()]
clauses=["p.nom LIKE '%dup%' ESCAPE '!'", "p.domicile LIKE '%démo 1,%' ESCAPE '!'", "b.commune LIKE '%brux%' ESCAPE '!'",'b.prix=1000.00','b.superficie=65.00']
pred=[lambda r:'dup' in r[0].lower(),lambda r:'démo 1,' in r[1].lower(),lambda r:'brux' in r[2].lower(),lambda r:Decimal(r[3])==1000,lambda r:Decimal(r[4])==65]
for mask in range(32):
 use=[i for i in range(5) if mask&(1<<i)]
 where=' AND '.join(clauses[i] for i in use) or '1=1'
 expected='\n'.join(r[5] for r in rows if all(pred[i](r) for i in use))
 actual=sql('SELECT b.id_bien FROM proprietaire p JOIN bien b ON b.proprietaire_id=p.id_proprietaire WHERE '+where+' ORDER BY b.id_bien;')
 assert actual==expected,(mask,actual,expected)
print('PASS SQL search truth table: 32 combinations (UI/SQLDB binding unverified)')
check('DB literal wildcard',fixture+"UPDATE bien SET commune='Test 100%_!' WHERE id_bien=900001; SELECT COUNT(*) FROM bien WHERE commune LIKE '%100!%!_!!%' ESCAPE '!'; ROLLBACK;",'1')
check('DB distinct communes',fixture+"SELECT COUNT(*) FROM (SELECT DISTINCT commune FROM bien WHERE commune LIKE 'TEST %') c; ROLLBACK;",'2')
check('DB commit persistence across independent clients',fixture+'COMMIT; SELECT COUNT(*) FROM proprietaire WHERE id_proprietaire=900001;','1')
check('DB reconnect persistence', 'SELECT prix FROM bien WHERE id_bien=900001;', '1000.00')
# Delete only the fixture PKs created above. Verify seed unchanged.
sql('START TRANSACTION; DELETE FROM proprietaire WHERE id_proprietaire IN (900001,900002); DELETE FROM locataire WHERE id_locataire=900001; COMMIT;')
assert sql('SELECT (SELECT COUNT(*) FROM proprietaire),(SELECT COUNT(*) FROM bien),(SELECT COUNT(*) FROM locataire),(SELECT COUNT(*) FROM location);')==before
print('PASS seed row counts preserved:',before)
