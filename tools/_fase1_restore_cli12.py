# -*- coding: utf-8 -*-
import oracledb
oracledb.init_oracle_client(lib_dir=r'C:\Program Files\Oracle Client for Microsoft Tools')
ora = oracledb.connect(user='TESTE', password='TESTE', dsn='10.1.1.241:1521/BDTESTE')
cur = ora.cursor()
cur.execute(
    "UPDATE TESTE.PCCLIENT SET CLIENTE='CERAMICA CARMELO FIOR LTDA', DTULTALTER=SYSDATE WHERE CODCLI=12"
)
print('restore rows', cur.rowcount)
ora.commit()
cur.execute('SELECT CODCLI, CLIENTE FROM TESTE.PCCLIENT WHERE CODCLI=12')
print(cur.fetchone())
ora.close()
