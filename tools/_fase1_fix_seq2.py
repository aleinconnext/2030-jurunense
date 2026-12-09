# -*- coding: utf-8 -*-
"""Alinha DFSEQ_PCMOVCOMPLE acima do maior NUMTRANSITEM em PCMOV e PCMOVCOMPLE."""
import oracledb

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()

cur.execute('SELECT NVL(MAX(NUMTRANSITEM),0) FROM TESTE.PCMOV')
vmax_mov = cur.fetchone()[0]
cur.execute('SELECT NVL(MAX(NUMTRANSITEM),0) FROM TESTE.PCMOVCOMPLE')
vmax_comp = cur.fetchone()[0]
vmax = max(vmax_mov, vmax_comp)
print(f'MAX PCMOV={vmax_mov}  MAX PCMOVCOMPLE={vmax_comp}  alvo={vmax}')

cur.execute('SELECT TESTE.DFSEQ_PCMOVCOMPLE.NEXTVAL FROM DUAL')
vcur = cur.fetchone()[0]
print(f'SEQ atual={vcur}')

if vcur <= vmax:
    diff = int(vmax - vcur + 200)
    print(f'Avançando sequence em +{diff}...')
    cur.execute(f'ALTER SEQUENCE TESTE.DFSEQ_PCMOVCOMPLE INCREMENT BY {diff}')
    cur.execute('SELECT TESTE.DFSEQ_PCMOVCOMPLE.NEXTVAL FROM DUAL')
    vnew = cur.fetchone()[0]
    cur.execute('ALTER SEQUENCE TESTE.DFSEQ_PCMOVCOMPLE INCREMENT BY 1')
    conn.commit()
    print(f'SEQ agora={vnew}')
else:
    print('Sequence já ok.')

# Conferir se sobrou NUMTRANSVENDA órfão da tentativa (rollback deve ter limpado)
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCMOV
 WHERE NUMNOTA=128557 AND CODFILIAL='8' AND DTMOV=DATE '2026-12-09'
""")
print('PCMOV 128557 filial 8 hoje:', cur.fetchone()[0])
cur.execute("""
SELECT COUNT(*) FROM TESTE.PCNFSAID
 WHERE NUMNOTA=128557 AND CODFILIAL='8' AND DTSAIDA=DATE '2026-12-09'
""")
print('PCNFSAID 128557 filial 8 hoje:', cur.fetchone()[0])
cur.execute('SELECT PROXNUMTRANSVENDA FROM TESTE.PCCONSUM')
print('PROXNUMTRANSVENDA:', cur.fetchone()[0])

conn.close()
print('OK')
