object FrmAutorizacao: TFrmAutorizacao
  Left = 246
  Top = 297
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Autoriza'#231#227'o'
  ClientHeight = 156
  ClientWidth = 358
  Color = 13120014
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object lblNomeEmpresa: TLabel
    Left = 0
    Top = 1
    Width = 12
    Height = 23
    Caption = '||'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -20
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label3: TLabel
    Left = 2
    Top = 40
    Width = 260
    Height = 16
    Caption = 'Entre com o Nome do Usu'#225'rio e sua Senha :'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label4: TLabel
    Left = 59
    Top = 64
    Width = 53
    Height = 16
    Caption = 'Matr'#237'cula'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label1: TLabel
    Left = 73
    Top = 96
    Width = 37
    Height = 16
    Caption = 'Senha'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object edSENHA: TEdit
    Left = 118
    Top = 95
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
  object fnMATRICULA: TEdit
    Left = 118
    Top = 62
    Width = 157
    Height = 21
    TabOrder = 1
    Alignment = taRightJustify
    NumbersOnly = True
    Text = ''
  end
end
