# -*- coding: utf-8 -*-
"""Cria situacao de teste: renomeia um cliente no Oracle com marcador F5."""
import oracledb
from datetime import datetime

oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
ora = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = ora.cursor()

# Escolhe um cliente real (nao 1/2/3 consumidor) com nome curto
cur.execute("""
SELECT CODCLI, CLIENTE FROM (
  SELECT CODCLI, CLIENTE FROM TESTE.PCCLIENT
   WHERE CODCLI > 10 AND CLIENTE IS NOT NULL AND LENGTH(CLIENTE) BETWEEN 5 AND 40
   ORDER BY CODCLI
) WHERE ROWNUM = 1
""")
row = cur.fetchone()
cod, nome_orig = row[0], row[1]
marcador = 'F5TESTE ' + datetime.now().strftime('%H%M%S')
novo = (marcador + ' ' + nome_orig)[:60]
print('CODCLI', cod)
print('ANTES ', nome_orig)
print('DEPOIS', novo)

cur.execute("""
UPDATE TESTE.PCCLIENT
   SET CLIENTE = :n
 WHERE CODCLI = :c
""", n=novo, c=cod)
print('rows', cur.rowcount)
ora.commit()

cur.execute('SELECT CODCLI, CLIENTE FROM TESTE.PCCLIENT WHERE CODCLI = :c', c=cod)
print('ora agora:', cur.fetchone())

# Garante so ATUALIZACLIENTE pendente (como a forca carga deixou)
cur.execute("""
SELECT ATUALIZACLIENTE, ATUALIZACLIENTEDTINI, ATUALIZACLIENTEDTFIM
  FROM TESTE.PCCAIXA WHERE NUMCAIXA=802
""")
print('flags:', cur.fetchone())
ora.close()

# grava o CODCLI em arquivo para o verify
open(r'C:\Users\alessandro\Downloads\2030-jurunense\tools\_fase1_cli_marcado.txt', 'w', encoding='utf-8').write(
    '%s|%s|%s\n' % (cod, nome_orig, novo))
