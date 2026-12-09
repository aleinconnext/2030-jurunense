# -*- coding: utf-8 -*-
"""Prepara situacao: limpa flag completa pendente, marca cliente 12 com DTULTALTER=hoje."""
import oracledb
from datetime import datetime

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
ora = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = ora.cursor()

# Zera pendencias (volta ao estado "sem carga no mesmo dia")
cur.execute("""
UPDATE TESTE.PCCAIXA
   SET ATUALIZACLIENTE='N',
       ATUALIZACLIENTEDTINI=TRUNC(SYSDATE),
       ATUALIZACLIENTEDTFIM=TRUNC(SYSDATE),
       ATUALIZAPRODUTO='N',
       ATUALIZAPRECOREGIAO='N',
       ATUALIZAPRECOEMBALAGEM='N',
       ATUALIZACESTABASICA='N',
       ATUALIZAEMPREGADO='N',
       ATUALIZAPLANO='N',
       ATUALIZAFORMAPG='N',
       ATUALIZAPCCOMISSAOPLPAG='N',
       ATUALIZAPCCOMISSAOUSUR='N',
       ATUALIZALAYOUT='N',
       ATUALIZASETOR='N',
       ATUALIZATRIBUTACAO='N',
       ATUALIZACFO='N'
 WHERE NUMCAIXA=802
""")
print('flags limpos', cur.rowcount)

marcador = 'F5TESTE ' + datetime.now().strftime('%H%M%S')
cur.execute('SELECT CLIENTE FROM TESTE.PCCLIENT WHERE CODCLI=12')
nome = cur.fetchone()[0]
# tira marcador anterior se houver
base = nome
if base.startswith('F5TESTE '):
    parts = base.split(' ', 2)
    base = parts[2] if len(parts) > 2 else base
novo = (marcador + ' ' + base)[:60]
cur.execute("""
UPDATE TESTE.PCCLIENT
   SET CLIENTE = :n, DTULTALTER = SYSDATE
 WHERE CODCLI = 12
""", n=novo)
print('cliente 12:', novo, 'rows', cur.rowcount)
ora.commit()

cur.execute("""
SELECT ATUALIZACLIENTE, ATUALIZACLIENTEDTINI, ATUALIZACLIENTEDTFIM
  FROM TESTE.PCCAIXA WHERE NUMCAIXA=802
""")
print('PCCAIXA:', cur.fetchone())
cur.execute('SELECT CODCLI, CLIENTE, DTULTALTER FROM TESTE.PCCLIENT WHERE CODCLI=12')
print('ORA 12:', cur.fetchone())
ora.close()

open(r'C:\Users\alessandro\Downloads\2030-jurunense\tools\_fase1_cli_marcado.txt', 'w', encoding='utf-8').write(
    '12|%s\n' % novo)
