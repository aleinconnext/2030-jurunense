# -*- coding: utf-8 -*-
"""Desabilita gatilho inválido TR_FUSIONTRAK_PCPEDC no BDTESTE (bloqueia INSERT PCPEDC)."""
import oracledb

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()

cur.execute("""
SELECT trigger_name, status, table_name
  FROM all_triggers
 WHERE owner='TESTE' AND trigger_name LIKE '%FUSIONTRAK%'
""")
print('Gatilhos FusionTrak:')
for r in cur:
    print(r)

print('Desabilitando TR_FUSIONTRAK_PCPEDC...')
cur.execute('ALTER TRIGGER TESTE.TR_FUSIONTRAK_PCPEDC DISABLE')
conn.commit()

cur.execute("""
SELECT trigger_name, status FROM all_triggers
 WHERE owner='TESTE' AND trigger_name='TR_FUSIONTRAK_PCPEDC'
""")
print('Status:', cur.fetchone())
conn.close()
print('OK')
