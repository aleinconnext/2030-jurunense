# Extrai do uFrmDanfe.dfm original só os datasets/pipelines/reports NFC-e (sem MFe/SAT/Barcode2D).
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'conversor-dfm'))
import dfmparse

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
SRC = os.path.join(ROOT, 'docs', 'Rotina2030_v36-main', 'uFrmDanfe.dfm')
OUT = os.path.join(ROOT, 'src', 'ui', 'uPDV.UI.Danfe.dfm')

KEEP = {
    'ImagemQrCode',
    'cds_pag', 'cds_det', 'cds_ide', 'cds_total', 'cds_infEvento', 'cds_protNFe', 'cds_dest',
    'ds_pag', 'ds_det', 'ds_ide', 'ds_total', 'ds_infEvento', 'ds_protNFe', 'ds_dest',
    'ppl_pag', 'ppl_det', 'ppl_ide', 'pipeline_total', 'ppl_infEvento', 'ppl_protNFe', 'ppl_dest',
    'ppDanfe_NFCe_Bobina', 'ppDanfe_NFCe_A4', 'ppDanfe_NFCe_Cancelamento_Bobina',
}

def main():
    print('lendo', SRC)
    raiz = dfmparse.parse(open(SRC, encoding='latin-1').read())
    raiz.name, raiz.cls, raiz.kind = 'FrmDanfe', 'TFrmDanfe', 'object'
    print('top:', [(c.name, c.cls) for c in raiz.children])
    novos = []
    for c in raiz.children:
        if c.name in KEEP:
            novos.append(c)
        elif c.name == 'QrCode':
            print('omitindo', c.name, c.cls)
        else:
            print('fora:', c.name, c.cls)
    raiz.children = novos
    # ppl_total pode existir com outro nome ligado a cds_total
    for c in list(raiz.children):
        if c.cls == 'TppDBPipeline' and c.name not in KEEP:
            print('pipeline extra', c.name)

    manter_props = {
        'Left', 'Top', 'Caption', 'ClientHeight', 'ClientWidth', 'Color',
        'Font.Charset', 'Font.Color', 'Font.Height', 'Font.Name', 'Font.Style',
        'PixelsPerInch', 'TextHeight', 'Position', 'BorderStyle', 'Visible',
    }
    raiz.props = [(k, v) for k, v in raiz.props if k in manter_props]
    raiz.setp('Caption', "'DANFE NFC-e'")
    raiz.setp('Visible', 'False')
    raiz.setp('BorderStyle', 'bsNone')
    raiz.setp('Position', 'poScreenCenter')
    raiz.setp('ClientWidth', '120')
    raiz.setp('ClientHeight', '80')

    # Remove eventos de report que ainda não ligamos (evita DFM órfão)
    for o in raiz.walk():
        o.props = [(k, v) for k, v in o.props if not k.startswith('On') and k not in (
            'BeforePrint', 'AfterPrint', 'OnGetText', 'OnPrint', 'OnDrawCommandCreate')]

    txt = '\n'.join(dfmparse.dump(raiz)) + '\n'
    open(OUT, 'w', encoding='latin-1', newline='\n').write(txt)
    print('gravou', OUT, 'bytes', len(txt), 'objs', len(raiz.children))
    for c in raiz.children:
        print(' ', c.name, c.cls)

if __name__ == '__main__':
    main()
