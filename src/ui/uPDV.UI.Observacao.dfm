object FrmObservacao: TFrmObservacao
  Left = 0
  Top = 0
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Observa'#231#227'o'
  ClientHeight = 189
  ClientWidth = 280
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
    Width = 280
    Height = 189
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
      Width = 280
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
        Caption = 'Observa'#231#227'o'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object btnFecharRotina: TSpeedButton
        Left = 250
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
    object Button1: TButton
      Left = 109
      Top = 153
      Width = 75
      Height = 25
      Caption = 'Confirmar'
      TabOrder = 1
    end
    object Memo1: TMemo
      Left = 16
      Top = 56
      Width = 249
      Height = 91
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      MaxLength = 75
      ParentFont = False
      ScrollBars = ssVertical
      TabOrder = 0
    end
    object Button2: TButton
      Left = 190
      Top = 153
      Width = 75
      Height = 25
      Caption = 'Cancelar'
      TabOrder = 2
    end
  end
end
