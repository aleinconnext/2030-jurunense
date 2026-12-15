# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
ora = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = ora.cursor()
cur.execute("""
SELECT NUMREGIAO, CODST FROM TESTE.PCTABPR WHERE CODPROD=38 ORDER BY 1
""")
print('ORA TABPR 38:', cur.fetchall())
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCTABPR WHERE NUMREGIAO=1
""")
print('ORA TABPR reg1:', cur.fetchone()[0])
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCEMBALAGEM E
 WHERE NVL(E.EXCLUIDO,'N')<>'S' AND NVL(E.PVENDA,0)>0
   AND NOT EXISTS (
     SELECT 1 FROM TESTE.PCTABPR T WHERE T.CODPROD=E.CODPROD AND T.NUMREGIAO=1)
""")
print('ORA emb sem tabpr reg1:', cur.fetchone()[0])
ora.close()
