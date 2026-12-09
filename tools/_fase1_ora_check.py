# -*- coding: utf-8 -*-
import oracledb

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()

print('=== PCMOV_UK ===')
cur.execute("""
SELECT cc.constraint_name, cc.column_name, cc.position
  FROM all_cons_columns cc
  JOIN all_constraints c ON c.owner=cc.owner AND c.constraint_name=cc.constraint_name
 WHERE c.owner='TESTE' AND c.constraint_name='PCMOV_UK'
 ORDER BY cc.position
""")
for r in cur:
    print(r)

print('=== PCMOV / PCNFSAID nota 128557 ===')
cur.execute('SELECT COUNT(*) FROM TESTE.PCMOV WHERE NUMNOTA=128557')
print('PCMOV numnota 128557:', cur.fetchone()[0])
cur.execute('SELECT COUNT(*) FROM TESTE.PCNFSAID WHERE NUMNOTA=128557')
print('PCNFSAID numnota 128557:', cur.fetchone()[0])
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, CODFILIAL, DTSAIDA, NUMCUPOM, CAIXA
  FROM TESTE.PCNFSAID WHERE NUMNOTA=128557 AND ROWNUM<=5
""")
for r in cur:
    print('PCNFSAID row:', r)

print('=== Contadores ===')
cur.execute('SELECT PROXNUMTRANSVENDA FROM TESTE.PCCONSUM')
print('PROXNUMTRANSVENDA:', cur.fetchone()[0])
cur.execute('SELECT MAX(NUMTRANSITEM) FROM TESTE.PCMOV')
print('MAX NUMTRANSITEM PCMOV:', cur.fetchone()[0])
cur.execute("""
SELECT last_number, cache_size FROM all_sequences
 WHERE sequence_owner='TESTE' AND sequence_name='DFSEQ_PCMOVCOMPLE'
""")
print('SEQ DFSEQ_PCMOVCOMPLE:', cur.fetchone())

print('=== PCMOV recentes filial 8 ===')
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, NUMTRANSITEM, CODPROD, QT, PUNIT, DTMOV
  FROM (
    SELECT * FROM TESTE.PCMOV
     WHERE CODFILIAL='8' AND DTMOV >= DATE '2026-12-01'
     ORDER BY NUMTRANSVENDA DESC
  ) WHERE ROWNUM <= 8
""")
for r in cur:
    print(r)

print('=== PCNFSAID recentes caixa 802 ===')
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, NUMCUPOM, CAIXA, DTSAIDA, VLTOTAL
  FROM (
    SELECT * FROM TESTE.PCNFSAID
     WHERE CODFILIAL='8' AND CAIXA=802
     ORDER BY NUMTRANSVENDA DESC
  ) WHERE ROWNUM <= 5
""")
for r in cur:
    print(r)

conn.close()
print('OK')
