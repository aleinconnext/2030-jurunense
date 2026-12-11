object FrmInserirLotesPedido: TFrmInserirLotesPedido
  Left = 0
  Top = 0
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Selecionar Lotes do Pedido'
  ClientHeight = 598
  ClientWidth = 696
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object WallpaperRotinaPC1: TPanel
    Left = 0
    Top = 0
    Width = 696
    Height = 598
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
      Width = 696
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
        Caption = 'Selecionar Lotes do Pedido'
      end
      object btnFecharRotina: TSpeedButton
        Left = 666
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
    object Label1: TLabel
      Left = 11
      Top = 565
      Width = 326
      Height = 13
      Caption = 'Duplo clique  na grade de lotes seleciona ou cancela o lote'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object GroupBox1: TGroupBox
      Left = 9
      Top = 49
      Width = 678
      Height = 177
      Caption = 'Produtos com Lotes'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 0
      object cxGridEndereco: TRxDBGrid
        Left = 2
        Top = 15
        Width = 674
        Height = 160
        Align = alClient
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Options = [dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
        ReadOnly = True
        DefaultRowHeight = 22
      end
    end
    object GroupBox2: TGroupBox
      Left = 9
      Top = 225
      Width = 678
      Height = 202
      Caption = 'Lotes'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 1
      object cxGrid1: TRxDBGrid
        Left = 2
        Top = 15
        Width = 674
        Height = 185
        Align = alClient
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Options = [dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
        ReadOnly = True
        DefaultRowHeight = 22
      end
    end
    object btnConfirmar: TButton
      Left = 574
      Top = 562
      Width = 113
      Height = 28
      Caption = '&Confirmar'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      TabOrder = 2
    end
    object GroupBox3: TGroupBox
      Left = 11
      Top = 427
      Width = 676
      Height = 132
      Caption = 'Lotes Selecionados'
      TabOrder = 3
      object cxGrid2: TRxDBGrid
        Left = 2
        Top = 15
        Width = 672
        Height = 115
        Align = alClient
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Options = [dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
        ReadOnly = True
        DefaultRowHeight = 22
      end
    end
    object btnCancelar: TButton
      Left = 449
      Top = 562
      Width = 113
      Height = 28
      TabOrder = 4
      Caption = 'Cancelar'
    end
  end
end
