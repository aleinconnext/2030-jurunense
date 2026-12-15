# Extrai ufrmRelatorioVendas.dfm do v36: UI Jurunense + mantém ReportBuilder (pp*).
# OraQuery/fields de query saem do DFM (consultas em FireDAC no .pas).
import os
import sys
import re

sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'conversor-dfm'))
import dfmparse
from converter import (
    wallpaper_winthor, JURU_AZUL, MAPA, COMUNS, FONTE, SEMPRE_REMOVER, COR_MAP, limpar_menu
)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
SRC = os.path.join(ROOT, 'docs', 'Rotina2030_v36-main', 'ufrmRelatorioVendas.dfm')
OUT = os.path.join(ROOT, 'src', 'ui', 'uPDV.UI.RelatorioVendas.dfm')

# Remove componentes de dados ODAC; mantém pp* / DataSource / ImageList não
REMOVER_CLS = re.compile(
    r'^T(Ora\w+|FD\w*|Uni\w*|Action|ActionList|cxImageList|OpenDialog|SaveDialog|'
    r'XMLDocument|ACBr\w+|Timer|ApplicationEvents)$'
)
REMOVER_NOME = {
    'qryVendas', 'qryPREST', 'qryPRESTTotal', 'qryCancelamentos', 'qryCOBRANCA',
    'ButtonPesquisaODAC1',
}


def limpar_rel(o, eventos):
    if o.cls == 'TWallpaperRotinaPC':
        wallpaper_winthor(o)
    novos = []
    for c in o.children:
        if c.name in REMOVER_NOME or REMOVER_CLS.match(c.cls or ''):
            # fields filhos de query também somem com o pai
            continue
        # fields TFloatField etc. só fazem sentido sob query — se sobrou solto, remove
        if c.cls and c.cls.endswith('Field') and c.name.startswith(('qry', 'FloatField', 'StringField')):
            continue
        novos.append(c)
    o.children = novos

    props = []
    for k, v in o.props:
        if k in SEMPRE_REMOVER or k.startswith('On'):
            if k.startswith('On'):
                eventos.append((o.name, k, v[0].split(' = ')[1]))
            continue
        if k == 'PopupMenu' and '.' in v[0]:
            continue
        props.append((k, v))
    o.props = props

    if o.cls in MAPA:
        nova, extras, add = MAPA[o.cls]
        permitidas = COMUNS | FONTE | extras
        if o.cls == 'TDBGrid':
            opcoes = o.getv('Options') or (
                '[dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, '
                'dgRowSelect, dgConfirmDelete, dgCancelOnExit]'
            )
            add = [('Options', opcoes), ('ReadOnly', 'True')]
            if o.get('Columns') is not None:
                permitidas = permitidas | {'Columns'}
        o.props = [(k, v) for k, v in o.props if k in permitidas]
        for k, val in add:
            o.setp(k, val)
        o.cls = nova

    for k, v in list(o.props):
        if k == 'Color' and v[0].split(' = ')[1] in COR_MAP:
            o.setp('Color', COR_MAP[v[0].split(' = ')[1]])

    for c in o.children:
        if c.cls in ('TMenuItem', 'TPopupMenu'):
            limpar_menu(c, eventos)
        else:
            limpar_rel(c, eventos)


def limpar_dataset_orfao(o):
    """DataSources não podem apontar para OraQuery removidas."""
    for x in o.walk():
        if x.cls == 'TDataSource':
            ds = x.getv('DataSet')
            if ds and ds.startswith('qry'):
                x.props = [(k, v) for k, v in x.props if k != 'DataSet']
        if x.cls in ('TRxDBGrid', 'TDBGrid'):
            # DataSource fica; amarra no .pas
            pass


def aj(r):
    r.kind = 'object'
    r.name, r.cls = 'FrmRelatorioVendas', 'TFrmRelatorioVendas'
    for k, v in [
        ('Font.Charset', 'DEFAULT_CHARSET'),
        ('Font.Color', 'clWindowText'),
        ('Font.Height', '-11'),
        ('Font.Name', "'Arial'"),
        ('Font.Style', '[]'),
        ('Color', JURU_AZUL),
        ('KeyPreview', 'True'),
    ]:
        r.setp(k, v)
    limpar_dataset_orfao(r)
    # DateEdit já virou DateTimePicker; Fnp → Edit; TcxButton → BitBtn pelo MAPA
    # Empregado: fnpCodFunc + edtFuncionario
    fn = None
    for x in r.walk():
        if x.name == 'fnpCodFunc':
            fn = x
            break
    if fn:
        fn.setp('NumbersOnly', 'True')
        fn.setp('Alignment', 'taRightJustify')
        fn.setp('Text', "''")


def main():
    print('lendo', SRC)
    raiz = dfmparse.parse(open(SRC, encoding='latin-1').read())
    eventos = []
    limpar_rel(raiz, eventos)
    aj(raiz)
    # pipelines: garantir DataSource aponta para dts* (já no DFM)
    txt = '\n'.join(dfmparse.dump(raiz)) + '\n'
    open(OUT, 'w', encoding='latin-1', newline='\n').write(txt)
    print('gravou', OUT, 'bytes', len(txt))
    # lista top-level
    for c in raiz.children:
        print(' ', c.name, c.cls)


if __name__ == '__main__':
    main()
