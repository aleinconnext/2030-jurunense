# -*- coding: utf-8 -*-
"""Desabilita gatilhos INVALID/ENABLED nas tabelas do gravaonline (homologação BDTESTE)."""
import oracledb

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()

tabelas = (
    'PCPEDC', 'PCPEDI', 'PCMOV', 'PCMOVCOMPLE', 'PCNFSAID', 'PCPREST',
    'PCNFBASE', 'PCVENDACONSUM', 'PCEST', 'PCCONSUM', 'PCUSUARI',
)

cur.execute("""
SELECT trigger_name, table_name, status,
       (SELECT status FROM all_objects o
         WHERE o.owner=t.owner AND o.object_name=t.trigger_name AND o.object_type='TRIGGER') AS obj_status
  FROM all_triggers t
 WHERE owner='TESTE'
   AND table_name IN ({})
 ORDER BY table_name, trigger_name
""".format(','.join("'"+x+"'" for x in tabelas)))

rows = cur.fetchall()
print('Gatilhos nas tabelas do envio:')
for r in rows:
    print(r)

# Também listar qualquer trigger inválido do schema
cur.execute("""
SELECT object_name, status FROM all_objects
 WHERE owner='TESTE' AND object_type='TRIGGER' AND status='INVALID'
 ORDER BY object_name
""")
invalids = cur.fetchall()
print('\nTriggers INVALID no schema TESTE:')
for r in invalids:
    print(r)

for name, in [(r[0],) for r in invalids]:
    print(f'Disabling {name}...')
    try:
        cur.execute(f'ALTER TRIGGER TESTE.{name} DISABLE')
    except Exception as e:
        print('  erro:', e)

conn.commit()

cur.execute("""
SELECT trigger_name, status FROM all_triggers
 WHERE owner='TESTE' AND trigger_name IN (
   SELECT object_name FROM all_objects
    WHERE owner='TESTE' AND object_type='TRIGGER' AND status='INVALID'
 )
""")
print('\nStatus após disable:')
for r in cur:
    print(r)

conn.close()
print('OK')
