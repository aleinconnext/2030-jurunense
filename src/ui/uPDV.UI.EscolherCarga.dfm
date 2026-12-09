object FrmEscolherCarga: TFrmEscolherCarga
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'For'#231'ar carga (F5)'
  ClientHeight = 420
  ClientWidth = 420
  Color = clBtnFace
  Font.Charset = ANSI_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Arial'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  TextHeight = 15
  object pnTitulo: TPanel
    Left = 0
    Top = 0
    Width = 420
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    Color = 13116686
    ParentBackground = False
    TabOrder = 0
    object lblTitulo: TLabel
      Left = 12
      Top = 10
      Width = 280
      Height = 19
      Caption = 'O que deseja atualizar do WinThor?'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWhite
      Font.Height = -16
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
  end
  object lblAjuda: TLabel
    Left = 16
    Top = 52
    Width = 388
    Height = 32
    AutoSize = False
    Caption = 
      'No mesmo dia o F5 n'#227'o reativa a carga sozinho. Cliente = incremen' +
      'tal; produtos/pre'#231'os = carga completa (preenche TABPR).'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -11
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object chkCliente: TCheckBox
    Left = 24
    Top = 100
    Width = 180
    Height = 21
    Caption = 'Clientes'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 1
  end
  object chkProduto: TCheckBox
    Left = 24
    Top = 128
    Width = 180
    Height = 21
    Caption = 'Produtos'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 2
  end
  object chkPreco: TCheckBox
    Left = 24
    Top = 156
    Width = 280
    Height = 21
    Caption = 'Pre'#231'os (regi'#227'o / embalagem / cesta)'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 3
  end
  object chkEmpregado: TCheckBox
    Left = 24
    Top = 184
    Width = 180
    Height = 21
    Caption = 'Empregados'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 4
  end
  object chkPlanoForma: TCheckBox
    Left = 24
    Top = 212
    Width = 320
    Height = 21
    Caption = 'Planos, formas de pagamento e comiss'#245'es'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 5
  end
  object chkFiscal: TCheckBox
    Left = 24
    Top = 240
    Width = 320
    Height = 21
    Caption = 'Layout, setor, tributa'#231#227'o e CFO'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 6
  end
  object chkCompleta: TCheckBox
    Left = 24
    Top = 276
    Width = 280
    Height = 21
    Caption = 'Carga completa (todos os grupos)'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 7
  end
  object btnClientes: TButton
    Left = 24
    Top = 312
    Width = 90
    Height = 28
    Caption = 'S'#243' clientes'
    TabOrder = 8
  end
  object btnCliProd: TButton
    Left = 120
    Top = 312
    Width = 120
    Height = 28
    Caption = 'Clientes + produtos'
    TabOrder = 9
  end
  object btnTudo: TButton
    Left = 246
    Top = 312
    Width = 70
    Height = 28
    Caption = 'Tudo'
    TabOrder = 10
  end
  object btnLimpar: TButton
    Left = 322
    Top = 312
    Width = 70
    Height = 28
    Caption = 'Limpar'
    TabOrder = 11
  end
  object btnOk: TBitBtn
    Left = 200
    Top = 368
    Width = 100
    Height = 36
    Caption = 'F6 - Atualizar'
    Default = True
    TabOrder = 12
  end
  object btnCancelar: TBitBtn
    Left = 310
    Top = 368
    Width = 90
    Height = 36
    Cancel = True
    Caption = 'Esc - Cancelar'
    TabOrder = 13
  end
end
