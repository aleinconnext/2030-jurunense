# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()
cur.execute("""
SELECT table_name, column_name, data_length
  FROM all_tab_columns
 WHERE owner='TESTE' AND column_name='VERSAOROTINA'
 ORDER BY table_name
""")
for r in cur:
    print(r)
conn.close()
