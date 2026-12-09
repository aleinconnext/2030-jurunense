object FrmCaixaSuspenso: TFrmCaixaSuspenso
  Left = 282
  Top = 317
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Caixa Suspenso'
  ClientHeight = 256
  ClientWidth = 393
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object WallpaperRotinaPC1: TPanel
    Left = 0
    Top = 0
    Width = 393
    Height = 256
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
      Width = 393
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
        Caption = 'Caixa Suspenso'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object btnFecharRotina: TSpeedButton
        Left = 363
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
    object Panel1: TPanel
      Left = 5
      Top = 49
      Width = 382
      Height = 202
      BevelInner = bvLowered
      TabOrder = 0
      object Label2: TLabel
        Left = 71
        Top = 119
        Width = 43
        Height = 13
        Caption = 'Senha   :'
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'MS Sans Serif'
        Font.Style = []
        ParentFont = False
      end
      object edSENHA: TEdit
        Left = 127
        Top = 113
        Width = 157
        Height = 21
        CharCase = ecUpperCase
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'MS Sans Serif'
        Font.Style = []
        ParentFont = False
        PasswordChar = 'X'
        TabOrder = 0
      end
      object SecretPanel1: TPanel
        Left = 6
        Top = 5
        Width = 360
        Height = 104
        Font.Charset = ANSI_CHARSET
        Font.Color = clBlack
        Font.Height = -19
        Font.Name = 'Times New Roman'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        BevelOuter = bvNone
        Caption = ''
        ParentBackground = False
        object lblSecret: TLabel
          Left = 0
          Top = 0
          Width = 360
          Height = 104
          Alignment = taCenter
          AutoSize = False
          Caption = 'Por Favor, Aguarde'#13#10'Dentro de instantes iremos lhe Atender'#13#10''#13#10'Obrigado'
          Layout = tlCenter
          Transparent = True
        end
      end
    end
  end
  object pnMenuFiscal: TPanel
    Left = 11
    Top = 215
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
