# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
c = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = c.cursor()
cur.execute("""
SELECT column_name FROM all_tab_columns
 WHERE owner='TESTE' AND table_name='PCCAIXA' AND column_name LIKE '%CLIENTE%'
 ORDER BY 1
""")
print('cols:', [r[0] for r in cur.fetchall()])
cur.execute("""
SELECT ATUALIZACLIENTE, ATUALIZACLIENTEdTINI, ATUALIZACLIENTEdTFIM
  FROM TESTE.PCCAIXA WHERE NUMCAIXA=802
""")
print('802:', cur.fetchone())
c.close()
