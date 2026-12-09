# -*- coding: utf-8 -*-
"""Avança PCVALECX_SEQ até ficar acima do MAX(NUMVALE) — homolog TESTE."""
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()
cur.execute('SELECT NVL(MAX(NUMVALE),0) FROM TESTE.PCVALECX')
mx = int(cur.fetchone()[0])
print('MAX NUMVALE', mx)
cur.execute('SELECT TESTE.PCVALECX_SEQ.NEXTVAL FROM DUAL')
nv = int(cur.fetchone()[0])
print('NEXTVAL atual', nv)
n = 0
while nv <= mx:
    cur.execute('SELECT TESTE.PCVALECX_SEQ.NEXTVAL FROM DUAL')
    nv = int(cur.fetchone()[0])
    n += 1
    if n > 100000:
        raise RuntimeError('loop')
print('avançou', n, 'NEXTVAL final', nv)
conn.commit()
conn.close()
