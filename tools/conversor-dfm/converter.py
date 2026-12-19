"""Converte os DFMs do 2030 original em DFMs VCL padrão para o PDV novo (ver docs/REGRAS-UI.md).

Uso: python converter.py <pasta-de-saida>
Requer Pillow. Gera .dfm e .json (lista de componentes e colunas) de cada tela convertida (Login, Principal,
VendaAssistida, Fechamento, LocalizarProduto, PesquisaPreco, ...).
"""
import os, re, sys, io, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dfmparse
from dfmparse import Obj
from PIL import Image

# Referência principal: docs/Rotina2030_v36-main neste repo (override via ORIG_2030)
_ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
_ORIG_PADRAO = os.path.join(_ROOT, 'docs', 'Rotina2030_v36-main')
ORIG = os.environ.get('ORIG_2030', _ORIG_PADRAO) + os.sep
ASSETS = os.environ.get('DESIGN_SYSTEM_ASSETS', r'C:\Users\alessandro\Downloads\2030-eng-reversa\docs\design_system\assets') + os.sep
# Fallback: DFMs que só existem em 2030-eng-reversa\fontes (ex.: Unt00100 se ausente no v36)
FONTES = os.environ.get('FONTES_2030', r'C:\Users\alessandro\Downloads\2030-eng-reversa\fontes') + os.sep

def caminho(arq):
    return arq if os.path.isabs(arq) else ORIG + arq

# Cores Jurunense (TColor = $00BBGGRR)
def tcolor(hexrgb):
    r, g, b = int(hexrgb[1:3], 16), int(hexrgb[3:5], 16), int(hexrgb[5:7], 16)
    return str(b << 16 | g << 8 | r)
JURU_AZUL = tcolor('#0E32C8')
COR_MAP = {'clHotLight': JURU_AZUL}

NAOVISUAL = re.compile(r'^T(\w*Field|FD\w+|Ora\w+|DataSource|pp\w+|ra\w+|ClientDataSet|Action|ActionList|ImageList|Timer|'
                       r'ApplicationEvents|cxImageList|OpenDialog|SaveDialog|XMLDocument|ACBr\w+|my\w+|DataSetProvider|\w*Report\w*)$')
SEMPRE_REMOVER = {'OldCreateOrder', 'ExplicitLeft', 'ExplicitTop', 'ExplicitWidth', 'ExplicitHeight',
                  'DataField', 'DataSource', 'Action', 'Images', 'ImageIndex', 'DropDownMenu'}

COMUNS = {'Left', 'Top', 'Width', 'Height', 'Anchors', 'Align', 'AutoSize', 'BorderStyle', 'Color', 'ParentColor',
          'ParentFont', 'ParentShowHint', 'ShowHint', 'Hint', 'TabOrder', 'TabStop', 'Enabled', 'Visible',
          'BiDiMode', 'ParentBiDiMode', 'Ctl3D', 'ParentCtl3D', 'BevelInner', 'Cursor',
          'Margins.Left', 'Margins.Top', 'Margins.Right', 'Margins.Bottom', 'AlignWithMargins'}
FONTE = {'Font.Charset', 'Font.Color', 'Font.Height', 'Font.Name', 'Font.Style'}

# classe original -> (classe nova, propriedades extras permitidas, propriedades a acrescentar)
MAPA = {
    'TDBEdit':           ('TEdit', {'CharCase', 'ReadOnly'}, []),
    'TDBText':           ('TLabel', set(), [('AutoSize', 'False'), ('Caption', "''")]),
    'TCurrencyEdit':     ('TEdit', {'ReadOnly'}, [('Alignment', 'taRightJustify'), ('Text', "''")]),
    'TFnpNumericEdit':   ('TEdit', set(), [('Alignment', 'taRightJustify'), ('NumbersOnly', 'True'), ('Text', "''")]),
    'TDateEdit':         ('TDateTimePicker', set(), []),
    'TcxButton':         ('TBitBtn', {'Caption'}, []),
    'TRxRichEdit':       ('TRichEdit', {'HideScrollBars', 'HideSelection', 'ReadOnly', 'ScrollBars'}, []),
    'TDBLookupComboBox': ('TComboBox', set(), [('Style', 'csDropDownList')]),
    'TDBGrid':           ('TRxDBGrid', {
        'Options', 'TitleFont.Charset', 'TitleFont.Color', 'TitleFont.Height',
        'TitleFont.Name', 'TitleFont.Style', 'ReadOnly', 'FixedCols'}, []),
    'TDBCheckBox':       ('TCheckBox', {'Caption'}, []),
}
# Opções padrão do TRxDBGrid (herda TDBGridOptions); DataSource é ligado em runtime via TDesenhoGrade.
RXGRID_OPCOES = '[dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]'

def png_hex(path, largura):
    im = Image.open(path).convert('RGBA')
    h = round(im.height * largura / im.width)
    im = im.resize((largura, h), Image.LANCZOS)
    b = io.BytesIO(); im.save(b, 'PNG', optimize=True)
    data = bytes([9]) + b'TPngImage' + b.getvalue()
    hx = data.hex().upper()
    return ['Picture.Data = {'] + [hx[i:i+64] for i in range(0, len(hx), 64)][:-1] + [hx[-(len(hx) % 64 or 64):] + '}'], len(data)

def wallpaper_winthor(o):
    """TWallpaperRotinaPC (moldura padrão das rotinas WinThor: faixa de título com a legenda e o botão fechar)
    -> TPanel com uma faixa de título em azul Jurunense (pnTituloRotina + lblTituloRotina + btnFecharRotina)."""
    legenda = o.get('Caption')  # pode ser literal quebrado em várias linhas (' ... ' + ' ... ')
    fechar = (o.getv('EnableFechar') or 'True') == 'True'
    manter = {'Left', 'Top', 'Width', 'Height', 'Align', 'Anchors', 'TabOrder', 'HelpContext'}
    o.props = [(k, v) for k, v in o.props if k in manter]
    o.cls = 'TPanel'
    for k, v in [('BevelOuter', 'bvNone'), ('Caption', "''"), ('Color', 'clBtnFace'), ('ParentBackground', 'False')]:
        o.setp(k, v)
    tit = Obj('object', 'pnTituloRotina', 'TPanel')
    for k, v in [('Left', '0'), ('Top', '0'), ('Width', o.getv('Width') or '100'), ('Height', '44'),
                 ('Align', 'alTop'), ('BevelOuter', 'bvNone'), ('Color', JURU_AZUL),
                 ('ParentBackground', 'False'), ('TabOrder', '99')]:
        tit.setp(k, v)
    lbl = Obj('object', 'lblTituloRotina', 'TLabel')
    for k, v in [('Left', '8'), ('Top', '12'), ('Width', '400'), ('Height', '19'),
                 ('Font.Charset', 'DEFAULT_CHARSET'), ('Font.Color', 'clWhite'), ('Font.Height', '-16'),
                 ('Font.Name', "'Arial'"), ('Font.Style', '[fsBold]'), ('ParentFont', 'False'),
                 ('Transparent', 'True')]:
        lbl.setp(k, v)
    if legenda is None:
        lbl.setp('Caption', "''")
    else:
        lbl.props.append(('Caption', list(legenda)))
    tit.children.append(lbl)
    if fechar:
        bt = Obj('object', 'btnFecharRotina', 'TSpeedButton')
        larg = int(o.getv('Width') or '100')
        for k, v in [('Left', str(larg - 30)), ('Top', '10'), ('Width', '23'), ('Height', '22'),
                     ('Anchors', '[akTop, akRight]'), ('Hint', "'Fechar'"), ('Caption', "'X'"), ('Flat', 'True'),
                     ('Font.Charset', 'DEFAULT_CHARSET'), ('Font.Color', 'clWhite'), ('Font.Height', '-16'),
                     ('Font.Name', "'Arial'"), ('Font.Style', '[fsBold]'), ('ParentFont', 'False'),
                     ('ParentShowHint', 'False'), ('ShowHint', 'True')]:
            bt.setp(k, v)
        tit.children.append(bt)
    o.children.insert(0, tit)

def secret_panel(o):
    """TSecretPanel (RxLib: painel com texto rolando) -> TPanel sem borda + TLabel lblSecret com as mesmas linhas;
    a rolagem é feita pelo código da tela."""
    linhas = []
    v = o.get('Lines.Strings')
    if v:
        for l in v[1:]:
            l = l.rstrip(')')
            if l:
                linhas.append(l)
    manter = COMUNS | FONTE
    o.props = [(k, v) for k, v in o.props if k in manter]
    o.cls = 'TPanel'
    for k, val in [('BevelOuter', 'bvNone'), ('Caption', "''"), ('ParentBackground', 'False')]:
        o.setp(k, val)
    lbl = Obj('object', 'lblSecret', 'TLabel')
    for k, val in [('Left', '0'), ('Top', '0'), ('Width', o.getv('Width') or '100'),
                   ('Height', o.getv('Height') or '100'), ('Alignment', 'taCenter'), ('AutoSize', 'False'),
                   ('Caption', "#13#10".join(linhas) if linhas else "''"), ('Layout', 'tlCenter'),
                   ('Transparent', 'True')]:
        lbl.setp(k, val)
    o.children.insert(0, lbl)

def cxgrid(o, colunas, eventos):
    """TcxGrid (DevExpress) -> TRxDBGrid: a TcxGridDBTableView de dentro vira as Columns do grid (mesmas
    legendas, campos e larguras do 2030) e o TcxGridLevel desaparece. Os eventos da view (OnDblClick,
    OnKeyPress, OnCustomDrawCell) vão para o .json, para serem ligados no código da tela."""
    view = next((c for c in o.walk() if c.cls == 'TcxGridDBTableView'), None)
    cols = []
    if view is not None:
        for k, v in view.props:
            if k.startswith('On'):
                eventos.append((o.name, k, v[0].split(' = ')[1]))
        for c in view.children:
            if c.cls != 'TcxGridDBColumn' or (c.getv('Visible') or 'True') == 'False':
                continue
            campo = (c.getv('DataBinding.FieldName') or "''").strip("'")
            cols.append({'campo': campo,
                         'titulo': c.getv('Caption') or "'%s'" % campo,
                         'largura': int(c.getv('Width') or '64'),
                         'alinh': 'taLeftJustify'})
    colunas[o.name] = cols
    o.props = [(k, v) for k, v in o.props if k in (COMUNS | FONTE)]
    o.children = []
    o.cls = 'TRxDBGrid'
    for k, v in [('Options', RXGRID_OPCOES), ('ReadOnly', 'True'), ('DefaultRowHeight', '22')]:
        o.setp(k, v)

def limpar(o, remover_nomes, colunas, eventos):
    if o.cls == 'TWallpaperRotinaPC':
        wallpaper_winthor(o)
    if o.cls == 'TSecretPanel':
        secret_panel(o)
    if o.cls == 'TcxGrid':
        cxgrid(o, colunas, eventos)
    novos = []
    for c in o.children:
        if c.name in remover_nomes or NAOVISUAL.match(c.cls):
            continue
        novos.append(c)
    o.children = novos
    # propriedades
    props = []
    for k, v in o.props:
        if k in SEMPRE_REMOVER or k.startswith('On'):
            if k.startswith('On'): eventos.append((o.name, k, v[0].split(' = ')[1]))
            continue
        if k == 'PopupMenu' and '.' in v[0]:
            continue
        props.append((k, v))
    o.props = props
    if o.cls in MAPA:
        nova, extras, add = MAPA[o.cls]
        permitidas = COMUNS | FONTE | extras
        if o.cls == 'TDBGrid':
            cols = []
            colv = o.get('Columns')
            if colv:
                txt = '\n'.join(colv)
                for it in txt.split('item')[1:]:
                    d = dict(re.findall(r'([\w\.]+) = (.*)', it))
                    if d.get('Visible', 'True') == 'False':
                        continue
                    cols.append({'campo': d.get('FieldName', "''").strip("'"),
                                 'titulo': d.get('Title.Caption', d.get('FieldName', "''")),
                                 'largura': int(d.get('Width', '64')),
                                 'alinh': d.get('Title.Alignment', 'taLeftJustify')})
            colunas[o.name] = cols
            # Mantém Columns do DFM original (TRxDBGrid = TDBGrid da RxLib); Options padrão Rx.
            opcoes = o.getv('Options') or RXGRID_OPCOES
            add = [('Options', opcoes), ('ReadOnly', 'True')]
            # Colunas ficam no children/props Columns — dfmparse guarda como prop multilinha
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
        if c.cls == 'TMenuItem' or c.cls == 'TPopupMenu':
            limpar_menu(c, eventos)
        else:
            limpar(c, remover_nomes, colunas, eventos)

def limpar_menu(o, eventos):
    p = []
    for k, v in o.props:
        if k in SEMPRE_REMOVER or k.startswith('On') or k in ('Bitmap.Data',):
            if k.startswith('On'): eventos.append((o.name, k, v[0].split(' = ')[1]))
            continue
        p.append((k, v))
    o.props = p
    for c in o.children:
        limpar_menu(c, eventos)

def declarar(o, out):
    for c in o.children:
        if c.name:
            out.append((c.name, c.cls))
        declarar(c, out)

def achar(o, nome):
    for x in o.walk():
        if x.name == nome: return x

def processar(arq, nome_form, classe_form, remover, ajustes, saida):
    raiz = dfmparse.parse(open(caminho(arq), encoding='latin-1').read())
    raiz.name, raiz.cls = nome_form, classe_form
    colunas, eventos = {}, []
    limpar(raiz, set(remover), colunas, eventos)
    ajustes(raiz)
    txt = '\n'.join(dfmparse.dump(raiz)) + '\n'
    open(saida + '.dfm', 'w', encoding='ascii', newline='\n').write(txt)
    decl = []; declarar(raiz, decl)
    json.dump({'decl': decl, 'colunas': colunas, 'eventos': eventos},
              open(saida + '.json', 'w'), indent=1, ensure_ascii=False)
    return raiz

LOGO = ASSETS + 'logo-jurunense-branco e vermelho.png'
MARCA = os.path.join(_ROOT, 'assets', 'marca') + os.sep
# Header da venda e do fechamento: ícone J (jota-b). Login: logo completa negrito.
LOGO_HEADER = MARCA + 'jota-b.png'
LOGO_LOGIN = MARCA + 'logo-jurunense-negrito.png'

def aj_principal(r):
    img = achar(r, 'Image1')
    linhas, n = png_hex(LOGO_HEADER, 90)
    img.props = [(k, v) for k, v in img.props if k != 'Picture.Data']
    img.setp('AutoSize', 'False'); img.setp('Proportional', 'True'); img.setp('Center', 'True')
    img.props.append(('Picture.Data', linhas))
    foto = achar(r, 'imgFOTO')
    linhas, n2 = png_hex(LOGO, 790)
    foto.setp('Center', 'True')
    foto.setp('Hint', "'Logo da loja: coloque Logo.png, Logo.jpg ou Logo.bmp na pasta do PDV2030.exe.'")
    foto.props.append(('Picture.Data', linhas))
    # TDBEdit -> TEdit: descrição/preço/embalagem são só exibição (bipagem é no edCODBARRA)
    for nome in ('dbDescProduto', 'dbpvenda', 'dbembalagem'):
        achar(r, nome).setp('ReadOnly', 'True')
    print('png bytes', n, n2)

def aj_va(r):
    # TPesquisarEditButton (componente de terceiros) -> rótulo + código + botão "..." + descrição
    i = next(k for k, c in enumerate(r.children) if c.name == 'edtCliente')
    e = r.children[i]
    lbl = Obj('object', 'lblCliente', 'TLabel')
    for k, v in [('Left', '141'), ('Top', '28'), ('Width', '39'), ('Height', '15'), ('Caption', "'Cliente'"),
                 ('Color', 'clWhite'), ('Font.Charset', 'DEFAULT_CHARSET'), ('Font.Color', 'clWhite'),
                 ('Font.Height', '-12'), ('Font.Name', "'Arial'"), ('Font.Style', '[]'), ('ParentColor', 'False'),
                 ('ParentFont', 'False'), ('Transparent', 'True')]:
        lbl.setp(k, v)
    ed = Obj('object', 'edtCliente', 'TEdit')
    for k, v in [('Left', '141'), ('Top', '46'), ('Width', '73'), ('Height', '24'),
                 ('Hint', "'Pressione a tecla CTRL + F3 para inicar a pesquisa.'"), ('ParentShowHint', 'False'),
                 ('ShowHint', 'True'), ('Alignment', 'taRightJustify'), ('NumbersOnly', 'True'),
                 ('Font.Charset', 'ANSI_CHARSET'), ('Font.Color', 'clWindowText'), ('Font.Height', '-13'),
                 ('Font.Name', "'Tahoma'"), ('Font.Style', '[]'), ('ParentFont', 'False'), ('TabOrder', '24'),
                 ('TextHint', "'C'#243'digo'"), ('Text', "''")]:
        ed.setp(k, v)
    bt = Obj('object', 'btnPesqCliente', 'TSpeedButton')
    for k, v in [('Left', '216'), ('Top', '47'), ('Width', '25'), ('Height', '22'),
                 ('Hint', "'Pressione aqui para iniciar a pesquisa'"), ('Caption', "'...'"),
                 ('ParentShowHint', 'False'), ('ShowHint', 'True'), ('Font.Charset', 'DEFAULT_CHARSET'),
                 ('Font.Color', 'clWindowText'), ('Font.Height', '-15'), ('Font.Name', "'MS Sans Serif'"),
                 ('Font.Style', '[]'), ('ParentFont', 'False')]:
        bt.setp(k, v)
    ds = Obj('object', 'edtClienteNome', 'TEdit')
    for k, v in [('Left', '241'), ('Top', '46'), ('Width', '250'), ('Height', '24'), ('TabStop', 'False'),
                 ('Color', 'clInactiveCaption'), ('Font.Charset', 'DEFAULT_CHARSET'),
                 ('Font.Color', 'clInactiveCaptionText'), ('Font.Height', '-13'), ('Font.Name', "'Tahoma'"),
                 ('Font.Style', '[]'), ('ParentFont', 'False'), ('ReadOnly', 'True'), ('TabOrder', '26'),
                 ('Text', "''")]:
        ds.setp(k, v)
    r.children[i:i + 1] = [lbl, ed, bt, ds]

def aj_fechamento(r):
    # logo do fornecedor (scbxLogoPCSistemas/Image1) -> ícone Jurunense; NF Paulista não se aplica ao PA (fica oculto)
    img = achar(r, 'Image1')
    linhas, n = png_hex(LOGO_HEADER, 90)
    img.props = [(k, v) for k, v in img.props if k not in ('Picture.Data', 'AutoSize')]
    img.setp('Proportional', 'True'); img.setp('Center', 'True')
    img.props.append(('Picture.Data', linhas))
    achar(r, 'dbchkNFPaulista').setp('Visible', 'False')

def herdar_fonte_base(r):
    # Tfrm00102 herda de ThrdBase (uhrdBase.dfm): vira TForm comum ('object') com a fonte que vinha da base
    r.kind = 'object'
    for k, v in [('Font.Charset', 'DEFAULT_CHARSET'), ('Font.Color', 'clWindowText'), ('Font.Height', '-11'),
                 ('Font.Style', '[]')]:
        if r.get(k) is None:
            r.setp(k, v)

def aj_localizar_produto(r):
    # frm00102 (P - Localizar Produto)
    herdar_fonte_base(r)

def aj_pesquisa_preco(r):
    # frm00100 (C - pesquisa de preço). imgFOTO: foto do produto; sem foto o 2030 mostrava Logo.jpg/bmp da loja
    achar(r, 'edCODBARRA').setp('Alignment', 'taCenter')
    for n in ('DBEdit1', 'DBEdit2', 'DBEdit3', 'DBEdit4', 'DBEdit5'):
        achar(r, n).setp('ReadOnly', 'True')
    foto = achar(r, 'imgFOTO')
    linhas, n = png_hex(LOGO, 484)
    foto.delp('Stretch')
    foto.setp('Proportional', 'True'); foto.setp('Center', 'True')
    foto.props.append(('Picture.Data', linhas))

def aj_sangria_suprimento(r):
    # frmSangria (J) / frmSuprimento (O): ceValor como o TCurrencyEdit (0,00 alinhado a direita)
    achar(r, 'ceValor').setp('Text', "'0,00'")

def aj_importacao(r):
    # frm20001 (F5 - Importação de Dados): TJvGIFAnimator (JVCL) -> TImage com o mesmo GIF (TGIFImage animado
    # pelo código da tela). Image.Data do JVCL = tamanho (4 bytes) + GIF; Picture.Data = nome da classe + GIF.
    gif = achar(r, 'gifProcessando')
    linhas = gif.get('Image.Data')
    hx = ''.join(l.split('{', 1)[1] if '{' in l else l for l in linhas).replace('}', '').replace(' ', '')
    data = bytes([9]) + b'TGIFImage' + bytes.fromhex(hx)[4:]
    hx = data.hex().upper()
    gif.props = [(k, v) for k, v in gif.props if k in ('Left', 'Top', 'Width', 'Height')]
    gif.cls = 'TImage'
    gif.setp('Center', 'True')
    gif.props.append(('Picture.Data', ['Picture.Data = {'] + [hx[i:i+64] for i in range(0, len(hx), 64)][:-1] +
                      [hx[-(len(hx) % 64 or 64):] + '}']))

def aj_produtos_confirmados(r):
    # frmItemPedido (F7 - Produtos Confirmados)
    achar(r, 'DBGrid1').setp('DefaultRowHeight', '22')

def aj_itens_pedido(r):
    # frmItensPedido (I - itens do pedido da venda assistida)
    achar(r, 'DBGrid1').setp('DefaultRowHeight', '22')

def aj_forma_pagto_pedido(r):
    # frmFormaPagtoPedido (O - forma de pagamento definida no pedido)
    achar(r, 'DBGrid1').setp('DefaultRowHeight', '22')

def aj_reimpressao_va(r):
    # frmReimpressaoVendaAssistida: edtNumPed (TCurrencyEdit) só com números, sem casas decimais
    e = achar(r, 'edtNumPed')
    e.setp('NumbersOnly', 'True')

def aj_cliente_balcao(r):
    # frmClienteBALCAO (B - dados do consumidor final)
    pass

def aj_autorizacao(r):
    # frm00900 (Unt00900): TFnpNumericEdit da matrícula -> TEdit numérico; remove PopupMenu cruzado
    m = achar(r, 'fnMATRICULA')
    m.setp('NumbersOnly', 'True')
    m.setp('Alignment', 'taRightJustify')
    emp = achar(r, 'lblNomeEmpresa')
    if emp.get('PopupMenu') is not None:
        emp.delp('PopupMenu')

def aj_observacao(r):
    # frmObservacao: Memo MaxLength 75 no DFM; gravação em NFSAID.OBS (40)
    pass

def aj_validar_ri(r):
    # frmValidarRI (V - Validar Produtos de Retirada Imediata). No v36 o form é "inherited" de ThrdBase.
    herdar_fonte_base(r)
    # fnCodBarraValida (TCurrencyEdit) é a bipagem: só números, alinhado à esquerda como no 2030
    e = achar(r, 'fnCodBarraValida')
    e.setp('Alignment', 'taLeftJustify')
    e.setp('NumbersOnly', 'True')
    achar(r, 'DBGridConferir').setp('DefaultRowHeight', '22')
    achar(r, 'DBGridConferidos').setp('DefaultRowHeight', '22')
    # Menu Fiscal (PAF-ECF) não se aplica ao caixa NFC-e: fica no lugar, invisível
    achar(r, 'pnMenuFiscal').setp('Visible', 'False')

def aj_inserir_lotes(r):
    # frmInserirLotesPedido (T - Selecionar Lotes do Pedido): os TcxGrid viraram TRxDBGrid no conversor;
    # o btnCancelar usava TAction (removida), então a legenda volta pela propriedade Caption.
    b = achar(r, 'btnCancelar')
    b.setp('Caption', "'Cancelar'")

if __name__ == '__main__':
    out = sys.argv[1]
    processar(FONTES + 'Unt00900.dfm', 'FrmAutorizacao', 'TFrmAutorizacao', ['ActionList_Local'],
              aj_autorizacao, out + '/uPDV.UI.Autorizacao')
    processar('ufrmObservacao.dfm', 'FrmObservacao', 'TFrmObservacao', [],
              aj_observacao, out + '/uPDV.UI.Observacao')
    processar('ufrmItensPedido.dfm', 'FrmItensPedido', 'TFrmItensPedido', [],
              aj_itens_pedido, out + '/uPDV.UI.ItensPedido')
    processar('ufrmFormaPagtoPedido.dfm', 'FrmFormaPagtoPedido', 'TFrmFormaPagtoPedido', [],
              aj_forma_pagto_pedido, out + '/uPDV.UI.FormaPagtoPedido')
    processar('ufrmValidarRI.dfm', 'FrmValidarRI', 'TFrmValidarRI', [],
              aj_validar_ri, out + '/uPDV.UI.ValidarRI')
    processar('ufrmInserirLotesPedido.dfm', 'FrmInserirLotesPedido', 'TFrmInserirLotesPedido', [],
              aj_inserir_lotes, out + '/uPDV.UI.InserirLotesPedido')
    processar('ufrmReimpressaoVendaAssistida.dfm', 'FrmReimpressaoVA', 'TFrmReimpressaoVA', ['Memo1'],
              aj_reimpressao_va, out + '/uPDV.UI.ReimpressaoVA')
    processar('ufrmClienteBALCAO.dfm', 'FrmClienteBalcao', 'TFrmClienteBalcao', [],
              aj_cliente_balcao, out + '/uPDV.UI.ClienteBalcao')
    processar(FONTES + 'Unt20001.dfm', 'FrmImportacao', 'TFrmImportacao', ['qryCargaDados'],
              aj_importacao, out + '/uPDV.UI.Importacao')
    processar(FONTES + 'Unt00800.dfm', 'FrmCaixaSuspenso', 'TFrmCaixaSuspenso', [],
              lambda r: None, out + '/uPDV.UI.CaixaSuspenso')
    processar('ufrmSangria.dfm', 'FrmSangria', 'TFrmSangria', [],
              aj_sangria_suprimento, out + '/uPDV.UI.Sangria')
    processar('ufrmSuprimento.dfm', 'FrmSuprimento', 'TFrmSuprimento', [],
              aj_sangria_suprimento, out + '/uPDV.UI.Suprimento')
    processar('ufrmItemPedido.dfm', 'FrmProdutosConfirmados', 'TFrmProdutosConfirmados', [],
              aj_produtos_confirmados, out + '/uPDV.UI.ProdutosConfirmados')
    processar('Unt00102.dfm', 'FrmLocalizarProduto', 'TFrmLocalizarProduto', [],
              aj_localizar_produto, out + '/uPDV.UI.LocalizarProduto')
    processar(FONTES + 'Unt00100.dfm', 'FrmPesquisaPreco', 'TFrmPesquisaPreco', [],
              aj_pesquisa_preco, out + '/uPDV.UI.PesquisaPreco')
    processar('Unt00300.dfm', 'FrmFechamento', 'TFrmFechamento', ['spfechar', 'Label8'],
              aj_fechamento, out + '/uPDV.UI.Fechamento')
    processar('Unt00001.dfm', 'FrmPrincipal', 'TFrmPrincipal',
              ['btnDesenvolvedor', 'poupMenuDesenvolvimento', 'Memo1', 'MemoComandoECF', 'SpeedButton1', 'reDadosTEF'],
              aj_principal, out + '/uPDV.UI.Principal')
    processar('fVendaAssistida.dfm', 'FrmVendaAssistida', 'TFrmVendaAssistida',
              ['Memo1'], aj_va, out + '/uPDV.UI.VendaAssistida')

NAVY = tcolor('#131D52')

def bmp_data_hex(raw):
    hx = raw.hex().upper()
    return [hx[i:i+64] for i in range(0, len(hx), 64)]

def wallpaper_hex(w, h):
    # faixa superior em degradê do azul Jurunense (tom claro) para branco, no mesmo desenho do original
    from PIL import Image
    top = (0xC3, 0xCC, 0xF1); im = Image.new('RGB', (w, h), (255, 255, 255))
    px = im.load()
    for y in range(h):
        t = min(1.0, y / (h * 0.55))
        c = tuple(round(top[i] + (255 - top[i]) * t) for i in range(3))
        for x in range(w): px[x, y] = c
    b = io.BytesIO(); im.save(b, 'PNG', optimize=True)
    data = bytes([9]) + b'TPngImage' + b.getvalue()
    hx = data.hex().upper()
    return ['Picture.Data = {'] + [hx[i:i+64] for i in range(0, len(hx), 64)][:-1] + [hx[-(len(hx) % 64 or 64):] + '}']

def aj_login_factory(orig_root):
    acoes = {x.name: x for x in orig_root.walk() if x.cls == 'TAction'}
    il = next(x for x in orig_root.walk() if x.cls == 'TcxImageList')
    imgs = []
    for it in '\n'.join(il.get('ImageInfo')).split('item')[1:]:
        m = re.search(r'Image.Data = \{(.*?)\}', it, re.S)
        imgs.append(bytes.fromhex(''.join(m.group(1).split())))
    def aj(r):
        for c in list(r.walk()):
            if c.cls == 'TcxButton':
                pass
        return
    return acoes, imgs

def processar_login(saida):
    orig = dfmparse.parse(open(ORIG + 'Unt00002.dfm', encoding='latin-1').read())
    acoes, imgs = aj_login_factory(orig)
    # antes de limpar, troca TcxButton+Action por TSpeedButton plano com legenda e imagem da ação
    for c in orig.walk():
        if c.cls == 'TcxButton':
            a = acoes[c.getv('Action')]
            novo = [(k, v) for k, v in c.props if k in ('Left', 'Top', 'Width', 'Height')]
            c.props = novo
            c.cls = 'TSpeedButton'
            c.setp('Caption', a.getv('Caption'))
            c.setp('Flat', 'True')
            c.setp('Layout', 'blGlyphTop')
            c.setp('Font.Charset', 'DEFAULT_CHARSET'); c.setp('Font.Color', NAVY)
            c.setp('Font.Height', '-12'); c.setp('Font.Name', "'Arial'"); c.setp('Font.Style', '[fsBold]')
            c.setp('ParentFont', 'False')
            c.props.append(('Glyph.Data', ['Glyph.Data = {'] + bmp_data_hex(imgs[int(a.getv('ImageIndex'))])[:-1]
                            + [bmp_data_hex(imgs[int(a.getv('ImageIndex'))])[-1] + '}']))
    texto = '\n'.join(dfmparse.dump(orig))
    import tempfile
    tmp = os.path.join(saida, '_login_pre.dfm'); open(tmp, 'w', encoding='latin-1').write(texto)
    def aj(r):
        global ORIG
        for x in r.walk():
            if x.name == 'imgOriginal':
                x.props = [(k, v) for k, v in x.props if k != 'Picture.Data']
                x.props.append(('Picture.Data', wallpaper_hex(410, 154)))
            if x.name == 'Image1':
                linhas, n = png_hex(LOGO_LOGIN, 312)
                x.props = [(k, v) for k, v in x.props if k != 'Picture.Data']
                x.setp('Proportional', 'True'); x.setp('Center', 'True')
                x.props.append(('Picture.Data', linhas))
            if x.name == 'Label4': x.setp('Caption', "'Frente de Caixa'")
            if x.name == 'Label5': x.setp('Caption', "'(PDV 2030)'")
            if x.name in ('Label4', 'Label5'): x.setp('Font.Color', NAVY)
            if x.getv('Font.Color') == '5120527': x.setp('Font.Color', NAVY)
            if x.name == 'fnMATRICULA':
                x.setp('BorderStyle', 'bsNone')
    global_orig = ORIG
    return tmp, aj

if __name__ == '__main__' and len(sys.argv) > 1:
    tmp, aj = processar_login(sys.argv[1])
    ORIG = ''
    processar(tmp, 'FrmLogin', 'TFrmLogin', ['Button1'], aj, sys.argv[1] + '/uPDV.UI.Login')
    os.remove(tmp)
