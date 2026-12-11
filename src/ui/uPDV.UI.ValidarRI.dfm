object FrmValidarRI: TFrmValidarRI
  Left = 110
  Top = 103
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption =
    'Validar Produtos de Retirada Imediata - Pressione ESC ou R para ' +
    'sair'
  ClientHeight = 569
  ClientWidth = 814
  Font.Name = 'MS Sans Serif'
  KeyPreview = True
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Style = []
  object WallpaperRotinaPC1: TPanel
    Left = 0
    Top = 0
    Width = 814
    Height = 569
    HelpContext = 1
    Align = alClient
    TabOrder = 0
    BevelOuter = bvNone
    Caption = ''
    Color = clBtnFace
    ParentBackground = False
    object pnTituloRotina: TPanel
      Left = 0
      Top = 0
      Width = 814
      Height = 44
      Align = alTop
      BevelOuter = bvNone
      Color = 13120014
      ParentBackground = False
      TabOrder = 99
      object lblTituloRotina: TLabel
        Left = 8
        Top = 12
        Width = 400
        Height = 19
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
        Caption =
          'Validar Produtos de Retirada Imediata - Pressione ESC ou R para ' +
          'sair'
      end
      object btnFecharRotina: TSpeedButton
        Left = 784
        Top = 10
        Width = 23
        Height = 22
        Anchors = [akTop, akRight]
        Hint = 'Fechar'
        Caption = 'X'
        Flat = True
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        ParentShowHint = False
        ShowHint = True
      end
    end
    object Label59: TLabel
      Left = 210
      Top = 57
      Width = 141
      Height = 16
      Caption = 'C'#243'd. &Barra/C'#243'd.Produto:'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object Label2: TLabel
      Left = 7
      Top = 57
      Width = 104
      Height = 16
      Caption = 'Qtde a Confirmar:'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object Label3: TLabel
      Left = 247
      Top = 78
      Width = 321
      Height = 13
      Caption =
        'Informe e pressione <Enter> ou Use a leitora de c'#243'digo de barras' +
        '.'
      Font.Charset = ANSI_CHARSET
      Font.Color = clRed
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object Label4: TLabel
      Left = 247
      Top = 93
      Width = 370
      Height = 13
      BiDiMode = bdLeftToRight
      Caption =
        'Para acessar "Qtde a Confirmar" digite por exemplo 2,5 e depois ' +
        'pressione  *'
      Font.Charset = ANSI_CHARSET
      Font.Color = clRed
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentBiDiMode = False
      ParentFont = False
    end
    object Label5: TLabel
      Left = 213
      Top = 78
      Width = 29
      Height = 13
      Caption = 'Dicas:'
      Font.Charset = ANSI_CHARSET
      Font.Color = clRed
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object Label12: TLabel
      Left = 7
      Top = 83
      Width = 135
      Height = 16
      Caption = 'C- Pesquisar Pre'#231'o'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'MS Sans Serif'
      Font.Style = [fsBold, fsUnderline]
      ParentFont = False
    end
    object fnpQtde: TEdit
      Left = 113
      Top = 53
      Width = 89
      Height = 26
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      ParentShowHint = False
      ShowHint = False
      TabOrder = 0
      Alignment = taRightJustify
      NumbersOnly = True
      Text = ''
    end
    object GroupBox1: TGroupBox
      Left = 6
      Top = 105
      Width = 801
      Height = 191
      Caption = 'Itens '#224' Confirmar'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clRed
      Font.Height = -16
      Font.Name = 'MS Sans Serif'
      Font.Style = []
      ParentFont = False
      TabOrder = 1
      object DBGridConferir: TRxDBGrid
        Left = 2
        Top = 22
        Width = 797
        Height = 167
        TabStop = False
        Align = alClient
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'MS Sans Serif'
        Font.Style = []
        Options = [dgTitles, dgIndicator, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
        ParentFont = False
        ReadOnly = True
        TabOrder = 0
        TitleFont.Charset = DEFAULT_CHARSET
        TitleFont.Color = clWindowText
        TitleFont.Height = -13
        TitleFont.Name = 'MS Sans Serif'
        TitleFont.Style = []
        Columns = <
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'NUMSEQ'
          Width = 30
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODAUXILIAR'
          Width = 103
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODPROD'
          Width = 62
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'DESCRICAO'
          Width = 235
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'PVENDA'
          Width = 61
          Visible = True
          end
          item
          Color = clMoneyGreen
          Expanded = False
          FieldName = 'QT'
          Width = 77
          Visible = True
          end
          item
          Color = 16776176
          Expanded = False
          FieldName = 'QTVALIDA'
          Title.Caption = 'Qt. Confirmada'
          Width = 90
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'EMBALAGEM'
          Title.Caption = 'Embalagem'
          Width = 74
          Visible = True
          end
          item
          Expanded = False
          FieldName = 'ITEMCESTA'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'UNIDADE'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODFORMULA'
          Width = 113
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODBASE'
          Width = 126
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'VOLUMEDESEJADO'
          Width = 85
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'SIGLAQUALIDADE'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'ALTERNATIVO'
          Visible = True
          end
          item
          Expanded = False
          FieldName = 'MARCA'
          Visible = True
          end>
        DefaultRowHeight = 22
      end
    end
    object GroupBox2: TGroupBox
      Left = 6
      Top = 309
      Width = 801
      Height = 216
      Caption = 'Itens Confirmados'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clNavy
      Font.Height = -16
      Font.Name = 'MS Sans Serif'
      Font.Style = []
      ParentFont = False
      TabOrder = 2
      object DBGridConferidos: TRxDBGrid
        Left = 2
        Top = 22
        Width = 797
        Height = 192
        TabStop = False
        Align = alClient
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'MS Sans Serif'
        Font.Style = []
        Options = [dgTitles, dgIndicator, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
        ParentFont = False
        ReadOnly = True
        TabOrder = 0
        TitleFont.Charset = DEFAULT_CHARSET
        TitleFont.Color = clWindowText
        TitleFont.Height = -13
        TitleFont.Name = 'MS Sans Serif'
        TitleFont.Style = []
        Columns = <
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'NUMSEQ'
          Width = 33
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODAUXILIAR'
          Width = 103
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODPROD'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'DESCRICAO'
          Width = 254
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'PVENDA'
          Visible = True
          end
          item
          Color = clMoneyGreen
          Expanded = False
          FieldName = 'QT'
          Width = 81
          Visible = True
          end
          item
          Color = 16776176
          Expanded = False
          FieldName = 'QTVALIDA'
          Title.Caption = 'Qt. Confirmada'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'EMBALAGEM'
          Title.Caption = 'Embalagem'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'UNIDADE'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODFORMULA'
          Width = 113
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'CODBASE'
          Width = 126
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'VOLUMEDESEJADO'
          Width = 85
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'SIGLAQUALIDADE'
          Visible = True
          end
          item
          Color = clInfoBk
          Expanded = False
          FieldName = 'ALTERNATIVO'
          Visible = True
          end
          item
          Expanded = False
          FieldName = 'MARCA'
          Visible = True
          end>
        DefaultRowHeight = 22
      end
    end
    object BtnLocalizar: TBitBtn
      Left = 704
      Top = 534
      Width = 103
      Height = 28
      Caption = 'Fecha&r'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -16
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 3
      TabStop = False
    end
    object fnCodBarraValida: TEdit
      Left = 352
      Top = 53
      Width = 185
      Height = 24
      Margins.Left = 5
      Margins.Top = 1
      AutoSize = False
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 4
      Alignment = taLeftJustify
      Text = ''
      NumbersOnly = True
    end
    object btnLiberarRI: TBitBtn
      Left = 6
      Top = 534
      Width = 160
      Height = 28
      Caption = 'Liberar a &Confer'#234'ncia'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -16
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 5
      TabStop = False
    end
    object btnMODIFICARPEDIDO: TBitBtn
      Left = 622
      Top = 51
      Width = 185
      Height = 25
      Caption = 'M - Inserir / Modificar Itens'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 6
      TabStop = False
    end
  end
  object pnMenuFiscal: TPanel
    Left = 369
    Top = 528
    Width = 143
    Height = 32
    BevelOuter = bvNone
    BorderStyle = bsSingle
    TabOrder = 1
    Visible = False
    object Label1: TLabel
      Left = 1
      Top = -1
      Width = 66
      Height = 15
      Caption = 'MENU FISCAL'
      Font.Charset = ANSI_CHARSET
      Font.Color = clBlack
      Font.Height = -11
      Font.Name = 'Arial Narrow'
      Font.Style = [fsBold, fsUnderline]
      ParentFont = False
    end
    object Label6: TLabel
      Left = 2
      Top = 14
      Width = 136
      Height = 15
      Caption = 'Usar bot'#227'o direito do Mouse aqui'
      Font.Charset = ANSI_CHARSET
      Font.Color = clMaroon
      Font.Height = -11
      Font.Name = 'Arial Narrow'
      Font.Style = []
      ParentFont = False
    end
  end
end
