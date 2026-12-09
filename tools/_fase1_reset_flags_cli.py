# -*- coding: utf-8 -*-
"""Zera ATUALIZACLIENTE (e datas) no caixa 802 para testar forçar carga só de clientes."""
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
c = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = c.cursor()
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
print('rows', cur.rowcount)
c.commit()
cur.execute("""
SELECT ATUALIZACLIENTE, ATUALIZACLIENTEDTINI, ATUALIZAPRODUTO
  FROM TESTE.PCCAIXA WHERE NUMCAIXA=802
""")
print('depois:', cur.fetchone())
c.close()
