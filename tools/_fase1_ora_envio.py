# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, NUMCUPOM, CAIXA, DTSAIDA, VLTOTAL, VERSAOROTINA
  FROM TESTE.PCNFSAID
 WHERE CODFILIAL='8' AND NUMNOTA=128557 AND DTSAIDA=DATE '2026-12-09'
""")
rows=cur.fetchall()
print('PCNFSAID hoje:', rows)
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCMOV
 WHERE CODFILIAL='8' AND NUMNOTA=128557 AND DTMOV=DATE '2026-12-09'
""")
print('PCMOV itens:', cur.fetchone()[0])
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCPREST
 WHERE CODFILIAL='8' AND NUMTRANSVENDA IN (
   SELECT NUMTRANSVENDA FROM TESTE.PCNFSAID
    WHERE CODFILIAL='8' AND NUMNOTA=128557 AND DTSAIDA=DATE '2026-12-09')
""")
print('PCPREST:', cur.fetchone()[0])
cur.execute("""
SELECT QTESTGER FROM TESTE.PCEST WHERE CODFILIAL='8' AND CODPROD=28
""")
print('PCEST CODPROD 28 QTESTGER:', cur.fetchone())
conn.close()
