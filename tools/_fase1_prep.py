# -*- coding: utf-8 -*-
"""Preparacao Fase 1: so SELECT no Firebird."""
import fdb
from datetime import date

fdb.load_api(r'C:\Program Files (x86)\Firebird\Firebird_2_5\bin\fbclient.dll')
DSN = r'localhost/3050:C:\Users\alessandro\Downloads\2030-jurunense\database\TSD_DADOS.GDB'
con = fdb.connect(dsn=DSN, user='SYSDBA', password='masterkey', charset='WIN1252')
cur = con.cursor()

cur.execute(
    'SELECT NUMCX, NUMCXFISCAL, CODFILIAL, CODFUNC, POSICAO, TIPOIMP, '
    'DTINICIO, PROXNUMAUX, NUMNOTAULT, SENHASANGSUPR FROM PARAMETRO'
)
row = cur.fetchone()
print('PARAMETRO NUMCX=%s NUMCXFISCAL=%s FILIAL=%s CODFUNC=%s POSICAO=%s TIPOIMP=%s' % row[:6])
print('  DTINICIO=%s PROXNUMAUX=%s NUMNOTAULT=%s SENHASANGSUPR=%r' % row[6:])

cur.execute("SELECT COUNT(*) FROM EMPREGADO WHERE COALESCE(SITUACAO, 'A') = 'A'")
print('operadores ativos:', cur.fetchone()[0])
cur.execute(
    "SELECT FIRST 8 CODFUNC, NOME, CODVEND FROM EMPREGADO "
    "WHERE COALESCE(SITUACAO, 'A') = 'A' ORDER BY CODFUNC"
)
print('amostra operadores (sem senha):')
for r in cur.fetchall():
    print(' ', r)

cur.execute('SELECT COUNT(*) FROM PCDETALHECUPOM')
print('PCDETALHECUPOM total:', cur.fetchone()[0])
cur.execute('SELECT COUNT(*) FROM PCDETALHECUPOM WHERE DATA >= ?', (date.today(),))
print('PCDETALHECUPOM hoje:', cur.fetchone()[0])
cur.execute('SELECT COUNT(*) FROM PCMEIOSPAGTO')
print('PCMEIOSPAGTO:', cur.fetchone()[0])
cur.execute(
    "SELECT FIRST 3 CODCLI, CLIENTE FROM CLIENTE WHERE CODCLI IN (1,2,3) ORDER BY CODCLI"
)
print('clientes consumidor:', cur.fetchall())
cur.execute(
    "SELECT FIRST 1 E.CODBARRA, E.CODPROD, P.DESCRICAO FROM EMBALAGEM E "
    "JOIN PRODUTO P ON P.CODPROD = E.CODPROD WHERE E.PVENDA > 0"
)
print('produto amostra:', cur.fetchone())

con.close()
print('prep ok')
