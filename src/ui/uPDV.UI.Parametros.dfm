object FrmParametros: TFrmParametros
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsSizeable
  Caption = 'Par'#226'metros'
  ClientHeight = 560
  ClientWidth = 720
  Color = 13115662
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Arial'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  TextHeight = 14
  object lblTitulo: TLabel
    Left = 0
    Top = 8
    Width = 720
    Height = 36
    Alignment = taCenter
    AutoSize = False
    Caption = 'Par'#226'metros do caixa'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object Label1: TLabel
    Left = 16
    Top = 520
    Width = 688
    Height = 24
    Alignment = taCenter
    AutoSize = False
    Caption = '(Esc)-Voltar   (F4)-Configura'#231#245'es NFC-e'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object grdParametros: TStringGrid
    Left = 16
    Top = 56
    Width = 688
    Height = 448
    ColCount = 2
    DefaultRowHeight = 22
    FixedCols = 1
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 0
    ColWidths = (
      220
      450)
  end
end
