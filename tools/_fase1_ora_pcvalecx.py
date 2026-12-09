# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
c = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = c.cursor()
cur.execute("""
SELECT NUMVALE, TIPO, VALOR, SUBSTR(HISTORICO,1,50)
  FROM TESTE.PCVALECX
 WHERE NUMVALE >= 141450
 ORDER BY NUMVALE
""")
print('PCVALECX:', cur.fetchall())
c.close()
