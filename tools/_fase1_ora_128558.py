# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, NUMCUPOM, CAIXA, DTSAIDA, VLTOTAL, VERSAOROTINA
  FROM TESTE.PCNFSAID
 WHERE CODFILIAL='8' AND NUMNOTA IN (128557,128558) AND DTSAIDA=DATE '2026-12-09'
 ORDER BY NUMNOTA
""")
print('PCNFSAID:', cur.fetchall())
cur.execute("""
SELECT NUMTRANSVENDA, NUMNOTA, CODPROD, QT, PUNIT FROM TESTE.PCMOV
 WHERE CODFILIAL='8' AND NUMNOTA=128558 AND DTMOV=DATE '2026-12-09'
""")
print('PCMOV 128558:', cur.fetchall())
cur.execute("""
SELECT NUMTRANSVENDA, PREST, VALOR, CODCOB FROM TESTE.PCPREST
 WHERE NUMTRANSVENDA=28340964
""")
print('PCPREST 28340964:', cur.fetchall())
cur.execute("SELECT QTESTGER FROM TESTE.PCEST WHERE CODFILIAL='8' AND CODPROD=28")
print('PCEST 28:', cur.fetchone())
conn.close()
