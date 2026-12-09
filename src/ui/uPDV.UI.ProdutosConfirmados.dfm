object FrmProdutosConfirmados: TFrmProdutosConfirmados
  Left = 88
  Top = 222
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Produtos Confirmados - Pressione ESC ou R para sair'
  ClientHeight = 391
  ClientWidth = 777
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object WallpaperRotinaPC1: TPanel
    Left = 0
    Top = 0
    Width = 777
    Height = 391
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
      Width = 777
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
        Caption = 'Produtos Confirmados - Pressione ESC ou R para sair'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object btnFecharRotina: TSpeedButton
        Left = 747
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
    object Panel2: TPanel
      Left = 6
      Top = 51
      Width = 754
      Height = 333
      TabOrder = 0
      object DBGrid1: TStringGrid
        Left = 1
        Top = 1
        Width = 752
        Height = 331
        Align = alClient
        Color = clWhite
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -16
        Font.Name = 'Times New Roman'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        ColCount = 7
        FixedCols = 0
        RowCount = 2
        Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
        DefaultRowHeight = 22
      end
    end
  end
  object pnMenuFiscal: TPanel
    Left = 523
    Top = 0
    Width = 143
    Height = 32
    BevelOuter = bvNone
    BorderStyle = bsSingle
    TabOrder = 1
    object Label3: TLabel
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
    object Label5: TLabel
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
