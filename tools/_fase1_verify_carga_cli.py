# -*- coding: utf-8 -*-
"""Confere flags PCCAIXA e amostra de clientes apos forcar carga so Clientes."""
import oracledb
import fdb

fdb.load_api(r'C:\Program Files (x86)\Firebird\Firebird_2_5\bin\fbclient.dll')
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')

ora = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = ora.cursor()
cur.execute("""
SELECT ATUALIZACLIENTE, ATUALIZACLIENTEDTINI, ATUALIZACLIENTEDTFIM,
       ATUALIZAPRODUTO, ATUALIZAPRECOREGIAO, ATUALIZAEMPREGADO,
       ATUALIZAPLANO, ATUALIZALAYOUT
  FROM TESTE.PCCAIXA WHERE NUMCAIXA=802
""")
print('PCCAIXA:', cur.fetchone())
ora.close()

fb = fdb.connect(
    dsn=r'localhost/3050:C:\Users\alessandro\Downloads\2030-jurunense\database\TSD_DADOS.GDB',
    user='SYSDBA', password='masterkey', charset='WIN1252')
fc = fb.cursor()
fc.execute('SELECT DATAHORAULTIMACARGA, IMPORTADO FROM PARAMETRO')
print('FB PARAMETRO:', fc.fetchone())
fc.execute('SELECT COUNT(*) FROM CLIENTE')
print('FB CLIENTE count:', fc.fetchone()[0])
fb.close()
