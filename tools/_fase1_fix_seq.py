# -*- coding: utf-8 -*-
"""Alinha DFSEQ_PCMOVCOMPLE acima do MAX(NUMTRANSITEM) no BDTESTE (homologação)."""
import oracledb

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
conn = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = conn.cursor()

cur.execute('SELECT NVL(MAX(NUMTRANSITEM),0) FROM TESTE.PCMOV')
vmax = cur.fetchone()[0]
cur.execute('SELECT TESTE.DFSEQ_PCMOVCOMPLE.NEXTVAL FROM DUAL')
vcur = cur.fetchone()[0]
print(f'MAX NUMTRANSITEM={vmax}  SEQ atual={vcur}')

if vcur <= vmax:
    diff = int(vmax - vcur + 100)
    print(f'Avançando sequence em +{diff}...')
    cur.execute(f'ALTER SEQUENCE TESTE.DFSEQ_PCMOVCOMPLE INCREMENT BY {diff}')
    cur.execute('SELECT TESTE.DFSEQ_PCMOVCOMPLE.NEXTVAL FROM DUAL')
    vnew = cur.fetchone()[0]
    cur.execute('ALTER SEQUENCE TESTE.DFSEQ_PCMOVCOMPLE INCREMENT BY 1')
    conn.commit()
    print(f'SEQ agora={vnew}')
else:
    print('Sequence já está à frente; nada a fazer.')

cur.execute('SELECT last_number FROM all_sequences WHERE sequence_owner=:o AND sequence_name=:n',
            o='TESTE', n='DFSEQ_PCMOVCOMPLE')
print('last_number:', cur.fetchone()[0])
conn.close()
print('OK')
