object FrmFechamento: TFrmFechamento
  Left = 302
  Top = 105
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Fechamento da Venda'
  ClientHeight = 652
  ClientWidth = 576
  Color = 13120014
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'MS Sans Serif'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object btnFechar: TSpeedButton
    Left = 484
    Top = 4
    Width = 23
    Height = 22
    Hint = 'Fechar'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = []
    Glyph.Data = {
      3E020000424D3E0200000000000036000000280000000D0000000D0000000100
      18000000000008020000000000000000000000000000000000000000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000
      FF000000FF0000FFC76B100000FF0000FF0000FF0000FF0000FF0000FF0000FF
      C76B100000FF0000FF000000FFC76B10C76B10C76B100000FF0000FF0000FF00
      00FF0000FFC76B10C76B10C76B100000FF000000FF0000FFC76B10C76B10C76B
      100000FF0000FF0000FFC76B10C76B10C76B100000FF0000FF000000FF0000FF
      0000FFC76B10C76B10C76B100000FFC76B10C76B10C76B100000FF0000FF0000
      FF000000FF0000FF0000FF0000FFC76B10C76B10C76B10C76B10C76B100000FF
      0000FF0000FF0000FF000000FF0000FF0000FF0000FF0000FFC76B10C76B10C7
      6B100000FF0000FF0000FF0000FF0000FF000000FF0000FF0000FF0000FFC76B
      10C76B10C76B10C76B10C76B100000FF0000FF0000FF0000FF000000FF0000FF
      0000FFC76B10C76B10C76B100000FFC76B10C76B10C76B100000FF0000FF0000
      FF000000FF0000FFC76B10C76B10C76B100000FF0000FF0000FFC76B10C76B10
      C76B100000FF0000FF000000FFC76B10C76B10C76B100000FF0000FF0000FF00
      00FF0000FFC76B10C76B10C76B100000FF000000FF0000FFC76B100000FF0000
      FF0000FF0000FF0000FF0000FF0000FFC76B100000FF0000FF000000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000
      FF00}
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
  end
  object BtnMinimizar: TSpeedButton
    Left = 452
    Top = 4
    Width = 23
    Height = 22
    Hint = 'Minimizar'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = []
    Glyph.Data = {
      DA050000424DDA05000000000000360400002800000014000000150000000100
      080000000000A401000000000000000000000001000000000000000000000000
      80000080000000808000800000008000800080800000C0C0C000C0DCC000F0CA
      A6000020400000206000002080000020A0000020C0000020E000004000000040
      20000040400000406000004080000040A0000040C0000040E000006000000060
      20000060400000606000006080000060A0000060C0000060E000008000000080
      20000080400000806000008080000080A0000080C0000080E00000A0000000A0
      200000A0400000A0600000A0800000A0A00000A0C00000A0E00000C0000000C0
      200000C0400000C0600000C0800000C0A00000C0C00000C0E00000E0000000E0
      200000E0400000E0600000E0800000E0A00000E0C00000E0E000400000004000
      20004000400040006000400080004000A0004000C0004000E000402000004020
      20004020400040206000402080004020A0004020C0004020E000404000004040
      20004040400040406000404080004040A0004040C0004040E000406000004060
      20004060400040606000406080004060A0004060C0004060E000408000004080
      20004080400040806000408080004080A0004080C0004080E00040A0000040A0
      200040A0400040A0600040A0800040A0A00040A0C00040A0E00040C0000040C0
      200040C0400040C0600040C0800040C0A00040C0C00040C0E00040E0000040E0
      200040E0400040E0600040E0800040E0A00040E0C00040E0E000800000008000
      20008000400080006000800080008000A0008000C0008000E000802000008020
      20008020400080206000802080008020A0008020C0008020E000804000008040
      20008040400080406000804080008040A0008040C0008040E000806000008060
      20008060400080606000806080008060A0008060C0008060E000808000008080
      20008080400080806000808080008080A0008080C0008080E00080A0000080A0
      200080A0400080A0600080A0800080A0A00080A0C00080A0E00080C0000080C0
      200080C0400080C0600080C0800080C0A00080C0C00080C0E00080E0000080E0
      200080E0400080E0600080E0800080E0A00080E0C00080E0E000C0000000C000
      2000C0004000C0006000C0008000C000A000C000C000C000E000C0200000C020
      2000C0204000C0206000C0208000C020A000C020C000C020E000C0400000C040
      2000C0404000C0406000C0408000C040A000C040C000C040E000C0600000C060
      2000C0604000C0606000C0608000C060A000C060C000C060E000C0800000C080
      2000C0804000C0806000C0808000C080A000C080C000C080E000C0A00000C0A0
      2000C0A04000C0A06000C0A08000C0A0A000C0A0C000C0A0E000C0C00000C0C0
      2000C0C04000C0C06000C0C08000C0C0A000F0FBFF00A4A0A000808080000000
      FF0000FF000000FFFF00FF000000FF00FF00FFFF0000FFFFFF00F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9D8D8D8D8D8D8D8D8D8D8D8F9F9F9F9F9F9F9F9
      F9D8D8D8D8D8D8D8D8D8D8D8F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9
      F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9F9}
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
  end
  object lblNomeEmpresa: TLabel
    Left = 2
    Top = 3
    Width = 197
    Height = 23
    Caption = 'Fechamento da Venda'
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
  object spCancelar: TSpeedButton
    Left = 503
    Top = 536
    Width = 61
    Height = 40
    Hint = 'U-Cancelar'
    Caption = 'Cancelar'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindow
    Font.Height = -11
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    Glyph.Data = {
      76050000424D7605000000000000360000002800000015000000150000000100
      180000000000400500000000000000000000000000000000000000FF0000FF00
      00FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF0000FF0000FF0000FF00ABABAB8A8A8A6767676363636363
      63838383A9A9A9C3C3C300FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF0000FF00B7B7B76F6F6F2525270A0A160303140202080000
      000000001F1F1F626262B4B4B400FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF00B9B9B951515D20205026268429298C26268C1E1E831212
      62070721040404191919424242C3C3C300FF0000FF0000FF000000FF0000FF00
      00FF00C8C8C89F9FA33333584444A44D4DBD4D4DBD4B4BBD4040B83636B02F2F
      AD2929AD1212650C0C1D171718474747B8B8B800FF0000FF000000FF0000FF00
      00FF009C9C9C4242675F5FB97070C77272C96161C05858BD5151BD4B4BBD4F4F
      BB4A4AB92C2CAB1818771010262F2F2F7E7E7EC8C8C800FF000000FF0000FF00
      B8B8B85F5F756565AE8181CFC2C2E7E2E2F4A2A2DC6767C36666C38080CEDADA
      F0C7C7EC3535B32626A8131369222222555555B6B6B600FF000000FF0000FF00
      8B8B915252878484CF8686D0ABABE1F2F2FBEBEBF89797DA7575CAE3E3F5F6F6
      FC9191D54444B92F2FAD2929AD141438393939A3A3A300FF000000FF0000FF00
      5E5E6D7F7FC19393D99595DA9C9CDED3D3F0FDFDFFCBCBECAFAFE3FFFFFFCDCD
      EC6A6AC44D4DBC3B3BB52B2BAD1A1A6A3535358D8D8D00FF000000FF0000FF00
      47475C9F9FDCA8A8DEA8A8DEA8A8DEB2B2E1F5F5FFF6F6FCF4F4FCEFEFF89898
      D76868C45656BD4747BC3434B02020872A2A3787878700FF000000FF0000FF00
      49495CAEAEE0BABAE5C1C1E8C1C1E8C1C1E8D7D7F1FFFFFFFFFFFFCECEF08080
      CE7171C95D5DBE5252BD3D3DB622228C3030419E9E9E00FF000000FF0000FF00
      4B4B5EBDBDE8C5C5EAD1D1EFD1D1EFCECEEFE0E0F5FFFFFFFFFFFFD1D1EF8989
      D47C7CCE6666C35252BD4343B928288C3D3D49B4B4B400FF000000FF0000FF00
      555561C2C2E7D2D2EFDFDFF6E8E8FBE7E7FBFCFCFFF2F2FCF8F8FDF1F1F9A5A5
      DC7D7DCE6666C35858BD4C4CBD2D2D8C626264C1C1C100FF000000FF0000FF00
      858588A4A4B8DFDFF6F2F2FFF2F2FFFCFCFFFCFCFEDCDCF3CCCCECFFFFFFDEDE
      F28D8DD46D6DC76262C14D4DBD34346197979700FF0000FF000000FF0000FF00
      A4A4A57B7B87DFDFF0F9F9FFFFFFFFFFFFFFF4F4FCCDCDEFBFBFE7ECECF9FBFB
      FFBCBCE67777CC6262C14444A45D5D63C4C4C400FF0000FF000000FF0000FF00
      C5C5C5808082AAAAB8EFEFFFF8F8FFF5F5FFE0E0F6C5C5EBB3B3E7BBBBE4CDCD
      ECBBBBE46D6DC75959B5323257B9B9B900FF0000FF0000FF000000FF0000FF00
      00FF00C0C0C0676767A7A7B6D1D1EAD5D5F0CCCCEEC1C1EAAFAFE09B9BDD8E8E
      D57D7DCE5C5CA944446A97979B00FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF00C6C6C68080827979879A9AB5BBBBE5B1B1E2A6A6DF9595DB7777
      BD5151875F5F759F9F9F00FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF00C5C5C5A5A5A582828752526049495C46465C46465C5D5D
      6D8B8B91B8B8B800FF0000FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000}
    Layout = blGlyphTop
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
    Spacing = 0
  end
  object sbDadosBalcao: TSpeedButton
    Left = 541
    Top = 210
    Width = 27
    Height = 39
    Hint = 'Dados Cliente Balc'#227'o'
    Caption = '&B'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -11
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    Glyph.Data = {
      76010000424D7601000000000000760000002800000020000000100000000100
      04000000000000010000120B0000120B00001000000000000000000000000000
      800000800000008080008000000080008000808000007F7F7F00BFBFBF000000
      FF0000FF000000FFFF00FF000000FF00FF00FFFF0000FFFFFF0033BBBBBBBBBB
      BB33337777777777777F33BB00BBBBBBBB33337F77333333F37F33BB0BBBBBB0
      BB33337F73F33337FF7F33BBB0BBBB000B33337F37FF3377737F33BBB00BB00B
      BB33337F377F3773337F33BBBB0B00BBBB33337F337F7733337F33BBBB000BBB
      BB33337F33777F33337F33EEEE000EEEEE33337F3F777FFF337F33EE0E80000E
      EE33337F73F77773337F33EEE0800EEEEE33337F37377F33337F33EEEE000EEE
      EE33337F33777F33337F33EEEEE00EEEEE33337F33377FF3337F33EEEEEE00EE
      EE33337F333377F3337F33EEEEEE00EEEE33337F33337733337F33EEEEEEEEEE
      EE33337FFFFFFFFFFF7F33EEEEEEEEEEEE333377777777777773}
    Layout = blGlyphTop
    NumGlyphs = 2
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
    Spacing = 0
  end
  object Shape1: TShape
    Left = 2
    Top = 300
    Width = 571
    Height = 183
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape2: TShape
    Left = 219
    Top = 48
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape3: TShape
    Left = 219
    Top = 90
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape4: TShape
    Left = 219
    Top = 131
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape5: TShape
    Left = 219
    Top = 173
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape6: TShape
    Left = 219
    Top = 216
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape7: TShape
    Left = 219
    Top = 260
    Width = 152
    Height = 39
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape8: TShape
    Left = 202
    Top = 491
    Width = 181
    Height = 44
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Shape9: TShape
    Left = 203
    Top = 536
    Width = 180
    Height = 41
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Label4: TLabel
    Left = 17
    Top = 56
    Width = 101
    Height = 27
    Caption = 'Sub.Total'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object lbltaxa: TLabel
    Left = 17
    Top = 96
    Width = 171
    Height = 27
    Caption = 'Vl.Outras Desp.'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label15: TLabel
    Left = 17
    Top = 137
    Width = 145
    Height = 27
    Caption = 'Vl.Desp. Adc.'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label19: TLabel
    Left = 17
    Top = 180
    Width = 84
    Height = 27
    Caption = 'Vl.Frete'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label17: TLabel
    Left = 17
    Top = 226
    Width = 129
    Height = 27
    Caption = 'Vl.Desconto'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label7: TLabel
    Left = 17
    Top = 266
    Width = 119
    Height = 27
    Caption = 'Vl. a Pagar'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label1: TLabel
    Left = 178
    Top = 137
    Width = 32
    Height = 27
    Caption = '(E)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label18: TLabel
    Left = 178
    Top = 178
    Width = 31
    Height = 27
    Caption = '(F)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label20: TLabel
    Left = 178
    Top = 224
    Width = 33
    Height = 27
    Caption = '(D)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label12: TLabel
    Left = 17
    Top = 502
    Width = 91
    Height = 27
    Caption = 'Vl. Pago'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label5: TLabel
    Left = 17
    Top = 542
    Width = 87
    Height = 27
    Caption = 'Vl.Troco'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label6: TLabel
    Left = 168
    Top = 500
    Width = 32
    Height = 27
    Caption = '(P)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label11: TLabel
    Left = 376
    Top = 267
    Width = 30
    Height = 27
    Caption = '(=)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label10: TLabel
    Left = 378
    Top = 224
    Width = 24
    Height = 27
    Caption = '(-)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label9: TLabel
    Left = 374
    Top = 181
    Width = 30
    Height = 27
    Caption = '(+)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label21: TLabel
    Left = 374
    Top = 137
    Width = 30
    Height = 27
    Caption = '(+)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label2: TLabel
    Left = 374
    Top = 96
    Width = 30
    Height = 27
    Caption = '(+)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Shape10: TShape
    Left = 405
    Top = 215
    Width = 115
    Height = 40
    Pen.Color = 16744448
    Shape = stRoundRect
  end
  object Label22: TLabel
    Left = 416
    Top = 153
    Width = 153
    Height = 15
    Caption = 'Ctrl+F5- Atualizar cobran'#231'as'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -12
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label16: TLabel
    Left = 416
    Top = 177
    Width = 108
    Height = 15
    Caption = 'C- Pesquisar Pre'#231'o'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -12
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label14: TLabel
    Left = 522
    Top = 224
    Width = 21
    Height = 27
    Caption = '%'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label3: TLabel
    Left = 210
    Top = 3
    Width = 84
    Height = 18
    Caption = 'Menu Fiscal'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = [fsUnderline]
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label23: TLabel
    Left = 210
    Top = 23
    Width = 191
    Height = 16
    Caption = 'Usar bot'#227'o direito do Mouse aqui'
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
  object sbObservacao: TSpeedButton
    Left = 541
    Top = 255
    Width = 27
    Height = 39
    Hint = 'Dados Cliente Balc'#227'o'
    Caption = '&OBS'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -11
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    Glyph.Data = {
      36040000424D3604000000000000360000002800000010000000100000000100
      2000000000000004000000000000000000000000000000000000000000000000
      0000000000000000000000000000000000000000000000000000000000000000
      0000000000000000000000000000000000000000000000000000000000000000
      000000000000000000000000000000000000421C11FF30140DD8190A06810304
      072A000000000000000000000000000000000000000000000000000000000000
      00030000000B000000080000000200000000663C2BD2B9C7D2FF7889A2FF2441
      82FF051033810000000000000000000000000000000000000000000000000000
      000C2C5D9CFF061434910000000C0000000241261B7E879AB2FFC8E3F5FF1F66
      B6FF2B6BA8FF0512368100000000000000000000000000000000000000000000
      000E3062A1FF3974ABFF071535910000000B1113162F488BC3FFDEFEFDFF51B4
      E3FF1F68B7FF3173AEFF06153881000000000000000000000000000000080000
      00173468A4FF71C3EEFF3875ACFF07163691000000121D446185479FD2FFDEFE
      FDFF59BFE9FF216BB9FF367BB3FF07173A8100000000000000001C3F6DBF1F4D
      91FF1F4C90FF70C3EEFF6EC2EDFF3F79AEFF5476A9FF8EA4C6FF6497C5FF4BA5
      D5FFDEFEFDFF61CAEFFF246FBCFF3B83B9FF08193D8100000000437EB8FF8FD3
      F3FF7DCBF0FF7BC9F0FF68C0EDFF76C7EFFF75C7EFFF95D4F3FFB8E2F7FF79B6
      DEFF4EAAD7FFDEFEFDFF68D4F4FF2875BEFF3F8BBEFF091B3F814683BBFF9CD9
      F5FF64BEEDFF61BDECFF60BCECFF5EBCEBFF5DBAEBFF5BBAEAFF82CAF0FFACDC
      F5FF7BB8DEFF51AEDAFFDEFEFDFF6EDDF8FF2C7BC2FF18448BFF4A87BFFFA9E0
      F6FF6DC5EFFF6BC3EEFF69C2EDFF67C2EDFF65C1EDFF64C0EDFF62BFECFF87CE
      F1FFC2E8F8FF6FA5D0FF54B1DCFFDEFEFDFF4FA6D4FF102B4E7E4E8CC2FFB3E5
      F8FF75CAF1FF74C9F0FF72C9EFFF70C7EFFF6FC6EEFF6CC5EEFF6BC4EEFF69C3
      EEFFABE0F6FFA4C2DEFF1C446184357FBCFF173A597E000000005190C6FFBEE9
      F9FF86D3F3FF97DAF6FF9BDBF5FF9FDDF6FF9BDBF4FF92D8F4FF88D3F3FF78CB
      F1FF9ADCF5FF77A6D0FF0000000A0000000000000000000000005494C8FFD4F2
      FCFFB3E6F8FFB0E5F8FFADE3F8FFAAE3F8FFA7E1F7FFA5DFF6FFA0DEF6FF9EDD
      F5FFB3E5F8FF4F8DC4FF000000090000000000000000000000005697CBFFE9F9
      FDFFE8F8FDFFE6F7FDFFE5F7FDFFE4F6FCFFE3F6FDFFE1F5FCFFDFF5FCFFDEF4
      FCFFDCF4FCFF5291C7FF0000000800000000000000000000000047789CC161A1
      D1FF61A1D1FF60A0D0FF60A0D0FF609FD0FF5F9FD0FF5F9FCFFF5E9ECFFF5E9E
      CEFF5E9DCEFF45769AC200000005000000000000000000000000000000040000
      0006000000060000000600000006000000070000000700000007000000070000
      0007000000070000000500000001000000000000000000000000}
    Layout = blGlyphTop
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
    Spacing = 0
  end
  object Label13: TLabel
    Left = 416
    Top = 132
    Width = 107
    Height = 15
    Caption = 'V - Teclas de atalho'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -12
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object dbchkNFPaulista: TCheckBox
    Left = 378
    Top = 65
    Width = 189
    Height = 17
    Caption = 'Gerar NF Pa&ulista/Alagoana?'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clBlack
    Font.Height = -12
    Font.Name = 'MS Sans Serif'
    Font.Style = [fsBold]
    ParentColor = False
    ParentFont = False
    TabOrder = 0
    Visible = False
  end
  object Panel4: TPanel
    Left = 0
    Top = 628
    Width = 576
    Height = 24
    Align = alBottom
    Color = clMenu
    TabOrder = 1
    object EdtMensagens: TEdit
      Left = 1
      Top = 1
      Width = 574
      Height = 22
      TabStop = False
      Align = alClient
      Color = clInfoBk
      Enabled = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clNavy
      Font.Height = -11
      Font.Name = 'MS Sans Serif'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 0
    end
  end
  object Panel2: TPanel
    Left = 0
    Top = 604
    Width = 576
    Height = 24
    Align = alBottom
    BevelInner = bvLowered
    TabOrder = 2
    object StatusBar1: TStatusBar
      Left = 2
      Top = 2
      Width = 572
      Height = 20
      Align = alClient
      Panels = <
        item
        Text = 'F1-D'
        Width = 35
        end
        item
        Text = 'F2-CHP'
        Width = 45
        end
        item
        Text = 'F3-CAR'
        Width = 50
        end
        item
        Text = 'F4-CHV'
        Width = 45
        end
        item
        Text = 'F5-TK'
        Width = 40
        end
        item
        Text = 'F6-BK'
        Width = 45
        end
        item
        Text = 'F7-NP'
        Width = 45
        end
        item
        Text = 'F8-Flex'#237'vel'
        Width = 70
        end
        item
        Text = 'F9-TEF'
        Width = 45
        end
        item
        Text = 'F10-CRED'
        Width = 50
        end>
    end
  end
  object Panel3: TPanel
    Left = 0
    Top = 582
    Width = 576
    Height = 22
    Align = alBottom
    BevelInner = bvLowered
    TabOrder = 3
    object stbCLIENTE: TStatusBar
      Left = 2
      Top = 1
      Width = 558
      Height = 19
      Align = alNone
      Panels = <
        item
        Text = 'Dados Cliente :'
        Width = 80
        end
        item
        Width = 5
        end
        item
        Text = 'Limite : 99.999,99 - Disp.: 99.999,99'
        Width = 290
        end>
    end
  end
  object edVLPAGO: TEdit
    Left = 206
    Top = 493
    Width = 170
    Height = 38
    Margins.Left = 8
    Margins.Top = 0
    AutoSize = False
    BorderStyle = bsNone
    Color = clBtnFace
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -29
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 4
    Alignment = taRightJustify
    Text = ''
  end
  object edVLTROCO: TEdit
    Left = 207
    Top = 538
    Width = 170
    Height = 38
    Margins.Left = 8
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -29
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 5
    Alignment = taRightJustify
    Text = ''
  end
  object edVLPAGAR: TEdit
    Left = 222
    Top = 51
    Width = 143
    Height = 32
    Margins.Left = 6
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 6
    Alignment = taRightJustify
    Text = ''
  end
  object DBGrid1: TRxDBGrid
    Left = 17
    Top = 312
    Width = 540
    Height = 154
    TabStop = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 7
    Options = [dgTitles, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgConfirmDelete, dgCancelOnExit]
  end
  object CurrencyEdit1: TEdit
    Left = 207
    Top = 495
    Width = 170
    Height = 38
    Margins.Left = 8
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -29
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 8
    Alignment = taRightJustify
    Text = ''
  end
  object edVLOUTRAS: TEdit
    Left = 222
    Top = 94
    Width = 143
    Height = 32
    Margins.Left = 6
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Color = clWhite
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 9
    Alignment = taRightJustify
    Text = ''
  end
  object edPERDESC: TEdit
    Left = 407
    Top = 218
    Width = 106
    Height = 32
    Margins.Left = 6
    Margins.Top = 0
    AutoSize = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 10
    Alignment = taRightJustify
    Text = ''
  end
  object edVLTOTALPAGAR: TEdit
    Left = 222
    Top = 264
    Width = 143
    Height = 32
    Margins.Left = 6
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Color = clWhite
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 11
    Alignment = taRightJustify
    Text = ''
  end
  object DBEdit1: TEdit
    Left = 222
    Top = 220
    Width = 139
    Height = 30
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 12
  end
  object DBEdit2: TEdit
    Left = 222
    Top = 178
    Width = 141
    Height = 32
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 13
  end
  object edVlDespesas: TEdit
    Left = 222
    Top = 136
    Width = 143
    Height = 32
    Margins.Left = 6
    Margins.Top = 0
    TabStop = False
    AutoSize = False
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 14
    Alignment = taRightJustify
    Text = ''
  end
  object scbxLogoPCSistemas: TScrollBox
    Left = 448
    Top = 0
    Width = 128
    Height = 70
    Margins.Left = 0
    Margins.Top = 0
    Margins.Right = 0
    Margins.Bottom = 0
    BorderStyle = bsNone
    Color = 13120014
    ParentColor = False
    TabOrder = 15
    object Image1: TImage
      Left = 8
      Top = 30
      Width = 101
      Height = 30
      Stretch = True
      Proportional = True
      Center = True
      Picture.Data = {
        0954506E67496D61676589504E470D0A1A0A0000000D494844520000005A0000
        005A080600000038A84102000007FF4944415478DAED5D59881D45143DB7BA5F
        A271628C262AAE1157E2826104714341310A2E09A2A86024A0414744BFFC5204
        976FBF2451820AA2A851C16890F8A111CDE092C4185108A2908C5110B74926A3
        C974F5F1E35527959E9E37FD5E576F2F5DD0F490BCE9AA3EEFD4A95BA76ED500
        4D694A539AD294A634A529451449F321DE0EAFF26FF216CB0351443754AA0BA3
        B970E10CCC19BB0ABEF2A1C180E97A4141ADA70F8DA0357386FFC137E3181868
        0160DA9E9AB144F58400368AC878A70FFB1D9E2202706CF6BF7367297CA41414
        A4C32F145D88760BE141661EF93806061E00704A49AD3907C08F249588845D01
        7DA02821883D08383B64616C990E638A20549EB4B07FDFFDFEE7BB5653EB15F0
        BCD0304C15C8E80953277A6274AC8B2A0814004AC940B3DD062A4FB574100EF9
        5FFCB69AEBD71F05CF8305709140A7AAAB324A90166400A1F294872078D01F1E
        59C5DBE1E1FAEB83AAB75DD51564191E59C515832D59835A8456AA7E20876D90
        07D1C20B9B82BA1045D50FE41DAB3888966CC6449D644FD50EE4ABE1D70DE44A
        0F86074196839A7C357CF914016A5854F599AC0F68725D41AE24D036C83A0886
        0E805C43B9A82CD071B9F0874756D655932B0BB40DB20EF450DD35B99240C735
        D91F1E59B9A9E69A5CB9A82371C6D7079A5C29A013416ECB452F206B004117EE
        9D2AB247FB7D14271F5BE579815F3126F70AB206F00A80E352ACB028C3FAF300
        5C52D48A8C5F194DEE412E4484E61E0078B4AB76902B0CD0BA081CFC3227237E
        364D8E03E7A564A66FB4FCA8BE948E44D3DE619C9C76C99F2444242019A2DFE2
        E81C34B999B074968B70A81F0CA2CA011DF793FDE11D7DE35D5406E8294DFBC3
        8CC9B9023D592E0E6F9073013A512E0E434DCE15E8C9D3EAFAAEF155368E2640
        0584B053020E73B970CEE8C920379AEC1CE8482E10CFBB68407607F4A19A1C36
        9A9C874637725100A313E5A201D92DD053E6C235203B05BA6F72E12A0BB4D95C
        C6C6BBC817E8B0BD9D411AEF222FA0E929423C1F2D5F34FC87FCE19D2BF9F0C3
        33F1D05B24A9BABCA4813C61FB1B00F0A2138ED783F3C778566B795FBC17E99B
        FB236C9709F6564273DF4FF24CF34CD57B1C7DC68259EAC245CFE3E995C31C1F
        1DC4AC393AC30EA69D22F217498956B01B469B6E4E723EC93FE8A6DC6BB3AA61
        749C8D5ACF8052407B57682F3A1B98BAA43F5516743105DF07CF1B07301B5D9C
        8880C97BCE05C0DC0A0174B4A3E74C00F8F7D028B8B7F06E1CC098A3469D5621
        A04F77F49CBDE6EA2DBC13119A414B03F863BA6F2CE5290AE747717989004783
        F9C20C3DD4C6E2EF34445429FF7F6746A0A3E72C2279B4888465C4D451B44372
        3E800B325AC51116BBCCFBA84E91944AC9C4EDC87E2E4808601E802B0CC865EC
        36F04CDDD79831473B60F4F63458A67DD96D19BB992D17CB4A8CA169EA5EE6F0
        99DB5C4CC12370B69A10CDCB201FD1EFDE4A720180B053DC99836C78A6CE8500
        169BB664A93F3A676A731A5955D36468465AFA33801F1D0C881AC091009E34CC
        52C59E312504F0148096219164E89D02E05700DFA719E0D3BCA867228F0D911F
        8D6C4B6721807B495E65D267FD226683A6AE1B00DC66BE702FA30C12C0E72232
        4ED29B4E0E5517A2FF7E3727AEA4282F939C0340E72921261A084CA4B1DAD156
        0A01205AEBB50EC6AE499EC72C92BF98F9BDCEE87904E6BE8EA4984BE5A1CBE6
        D92D921B627533A3C7F1CFEEDDBBE7D918B934629ECB68C4D8257AC69B11C82E
        65C46AF30C92EFE5D0EE57AD41D65DF733F70B0C2342476E5ED4E80F49CEB358
        A8B2B4357A79922791FCC421C8766FBED239D031B03F70D405E360FF44F2C638
        6069404FFA2CC9A524471C831C916C23805CE40E164B2E73A4D3499A4D92AF93
        5C3485DEFAB1CB4BF8DCA524DF99E2D9AEDA79532E6C4E007B6D0E2FA12D49D2
        A6E7DC43F2B414ED5A407239C9F5533CCF25C89F4D67F2F77CDA6E4C3E88F6AE
        D3AD2616558E0DFD788C3B6EFC84ED007E01306AEA9B03E05400E79AEB880ECF
        7061EE477BCC2F17912F4CECACF39ECA82E4B38EF52F1E42055DF698C0F1409D
        348EACEA5532A4C7B85A9969EC26E331BB6650D25251D861D225392E9345D3ED
        11001701D8639953F9E5DE59FBAFFF332ED844460F240D199499BE275D2A4790
        6901BD5C44462DCF24FF6C5211D146A3B60078C4B0B91FB396A245E52744E463
        E399E8DC8E9E4F61D63C0F60C8B0BBD5272047EFF28688DC65669ABA572F5D1C
        F820D1F917EF0258D22760474CDE60BCEBA0175D76B6B5C2541C69D89D003E34
        204FD49CC93E802F01DC2A22FBEDB1A9B4CD42D6E0B80FC05263A7B62216D454
        2E3E05B0584476773A4EBEF0ED6FD62AF0BE356BD62C05F09261054B4E2DE826
        84D306E4B701DC2022A3AE40CE6539DFF2AF1F4B08F8AB58ECB63D1337D150E5
        E4486BF6789D71E522EF41570860BB3DBB482EB19CC0FAE4085AC6FB71245F8C
        4D9575C900DB53FBD7F6EEDD7B52D959AE4E7C11F3F3B5243726BC705800B849
        DEC996C8EECCD5F22C494A84E4DD243725E8A46BD02370E3E3C37724EFB37A9C
        D7575B3E62EC56246F21F93EC9FF125CB8094B62C2145F4068F5908904D76FBF
        F1AAEF20D92A83C565241A1EE2E3923C1BC0CDE61AC4C13CECA95C3CC672AEA5
        43BAF11600EB00AC15911FE2594B45A6A64989DB369499D686D6BF9F8CF6E98A
        9702B818C099004EC4F449E37B00FC0EE02700DF0641F095EFFB5F8BC88E58B8
        2645035C2AD009AB362AC9B031CC3B16ED33478F013060F9DE21DA79C9A300FE
        04F0A7393A33FE8546EC0D2BFF87230B065D2CE6853D7E698CF716D4E12F7496
        BD336C1A2D3EA0DBCD96BAA6E07FA6B740141A84CA380000000049454E44AE42
        6082}
    end
  end
end
