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
  object DBGrid1: TStringGrid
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
    ColCount = 3
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
    DefaultRowHeight = 30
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
        0954506E67496D61676589504E470D0A1A0A0000000D49484452000000650000
        002008060000000BE9B610000008EA4944415478DAED9A7B8C5D5515C67FEBDC
        DB76CAF4058522A09556832480D0120B883045A0340AC64A41D408451E0D9A60
        2446E561CA2348107984F7C3181512512CAFD64279C416902250682950CAA33C
        A4425B5A4BDBE9CC74EEBD9F7FF43BB073B8736746245A72577273E6ACBDF6DA
        7BAF75D6B7D75E7BA0494D6A52939AD4A48F9834834C6D6D65B5E19FFF9E3123
        93542EFC4A4D8B35E9634D512F42E23C6AFAE2E8A319901D42A55AAB294A44A9
        9A6DEE18C23E139670E35DBB002D400DC8806723E27A495944D4FEA7112E0540
        44A8517B2399A27C23B9DEC6EBAB4C4AE50F70E691D9D887532E4D479011D032
        00DAD72FE084EFDF0C5C56E8351FB81E2879024A9D2329CB3F8088A85A267373
        CD6D51AF2D5F483D7EA25779FF44BE1411D582614A11514978A5C218FDD157B7
        6F1D99F76C514FA66F4E799F36D25DADD4AAB58EAC541A4A67E53E16AD99CC81
        478C49643AAD639D0DDE5D371C0BD1E385A4135383B61EF9F5A252D2D088D890
        3BD8CECBBFF68A9D330468CF8D93B7F7535FDEB7D5CEE9C80D1F11353F7399C1
        401611EDA94C4F86CF1A005B069165A5D2506AB5FBD9BCF9EB0858B8700DB03F
        702230C84E19E8C1CE9274AFA4D992764E1676A6F973240D97B4A7DFE74A9A2A
        699CA4BB25CD9734C97273259D98E8D8DB7DEE9574B279D7FAFD37924E95F418
        F0BCA467249D9647939FC3245D042C0296028B25FD4AD288DCD0926EB0BE1B25
        4D97F4B8F52D9674B2E54A7E4E97F477E055E045F79B6C8794FDFCB2A459C0F3
        C052490F4A9A923BADEF98DCB6257AF4A5319768D26ED2C163EFD531FB0FF6E7
        9CE5F828690FBD4FF7987757C2DB2D31E89D097F94A489C9FB0249EFF8EF7649
        C7276D97253A0E4FF8579AF78A1AD3341B7B7B490B7B90794AD2084999A47FF4
        A2EFDB1EF72709AFB320739265A635D0737A026F7D8F94DAA60DC36A2B573F10
        0F2D9F1CB73DD621C8C21BBB950DA9D3ADDD10D3E1BDA2C8EF325455FCDEEDA8
        1BE9B6A586C2AA7F9B121DDD75F8EF26BC37808B80791EBB06FCD0B0751E30DE
        FD2E060E306F13300E38DB70B2D1BA6A8E805F008F24FA7EE0714FF41ADE0076
        063E0D3C08DC0F6C236914709D659F05BE061C023CEAF55F2A69AC2131EBDD29
        13676CD9940E39EAB9ECB7F75C21697FAD58B13D5B3CFCDE66ED4915B3B80C28
        F9178571727E2E9FCA5C0BEC05B401EB13D9520F3AF279E7EF028E8D88B380AF
        00FFB4CC7049C380236DD475C073C0AEC0CBC05AAFE3484965CB94CCFB46449C
        0D7C15586D7D3B14F6D291C09F80E9C02DC0711171153025C94E1701838151C0
        53767AE67936DE42129828FB7941126E3986B7481A6448C821A826E92EB7DF6A
        5E97A4B13E5886A43F98DF2D6907490725BA9F2C8CDF96B45D901C5053FE2F2D
        FBB4DFDFF4DCF2B93F6EFE3249BB4A7AB71758EA34842DF6FBF27CDCC238CBBC
        9EA30DB5455A2B6982A41FDB2EDD0DC6BC22B5772F29F1BC2DCFAEAEC50C1A84
        3D7BAAA49B23A23331DE8FF2D4115898785DD63B222296E7FB4F4FE722609E23
        B0C55F2089DE9DF21456D23E0DBEA58AB39B3CBB2A27EB5B6F581A0A2C034E32
        7F3330DA6DEB0CB159029524FAD2F49D889829E91147E05E86C671C0B6C0F9C0
        CC040D2E04FE020CF06F24B0D2D14CBD4CF3834E9938313F2BCC31AE8E01BE00
        3C24E9062FE6BBC0244FB203F8BD7BBFE5C954819B245D0F4CF4C4AB895394EC
        391DCE66AA7EAEB45C05F896A4E5C6FE736CAC529242E758AF9C97EB32BF1C11
        6B25FD15F80EF029606F1B6D1C70A6F7B25B22E251E37BAA33D797F32A40ABA4
        33813DECF0539C7D3E0E7CC6633C9CACEF30E056E05FC019C064E075E0B4E443
        555F20AC944049572FA17F42D26F5FF54EA30A507489FB0E700614921EE845C7
        E5EEB3D4EFAB7C16C8E7F19CF9AB0D43A30D713DD1648FFBAADFDF483323C396
        24BD2669602193DB64D8CAE91AF739BBC178F325B5E6EBED4FB922F3F3A01ED2
        C997251D933B31913FCE6D1D92D648FAB57F4B242D92B4ADA4F17E5F92A68789
        5376F259678317FD84A4739DBE2E917486FBDCE6F7FB240D4AE6FE47F3E74A6A
        316F8CF7BC95C6FA356EDF2F5FAFA43BDC6F569A15499A99F0C3FBCF75925E97
        54F5FEF19AA48BBDB79592B47891D7B0D976B930D9ABA24FB5AFA2639283CEC1
        C09E868F65C04311B1293D9D2627DE810EE38D11B1B2BFB5ABA474B18BA1E1B5
        DEEA468DEA4B85398E0446A4732B964C1A9DBA0BF36B7556256055446C4AE612
        89ED467B5F7A2B3FF97FD8025FD61BCC35E2F53B44BDA8E2B87DBD1EA8D32FEB
        8F8EE25C7B9A7BBDACE93F299CF63B520A0AB2E246DD4B25362F4CEABFF041A8
        8708D8D1595327B09D93860D92867BD37D3E223A256DE7F9AEB3CEB233A5F5EE
        D762952B2CBF9B4B482F4444B72376A865D600EB23A2CBBA4A96DD31B169C567
        9B5D6CB78AB3ADFCFDDD8878FB4339E5FFF6224E5A06FC2C22EE90F414700DF0
        A2B3AB0E1B601230D559D2EE86DCDF019F032E7775FB05C3E4293E9D67CE9676
        77167A940F7E259FE24F05E646C47C499F3754AF75965A019E0076B2B35638C3
        6BB5BEA5FE609E8E88C5F560B2CCD64D65E03047E62780E1C04DC0D5BE5EB8D2
        469F63C34D93341338DEE593A14EF1AFB6E186005D1131C74E7F1618E672CE22
        3BABDD4E1C27E925A7EB11110B24C9FD9F9674A4F7DE579CCA4F005E8A8887BD
        E77E12585C2F30B676A76C008E00F6B141071B8EFE1C111B25DD0E5C65C3AE06
        4E078E05DE317475FB407794790F002F25F727AB24AD05BEE9DA557E506E07EE
        068E069E013A0C652DBE53CAECC0FDBCC9AFF2396DBCA443EDE0DBD32B80BE95
        EEB70E1A039C1F1107DA411B813B813992CE713DEA263B6581BFDA36E00A47CE
        3676E613C09B3EFC1EE082E2404953ECF0D723627644CC02DE0676888875C06C
        E06460B02168802FD2F21BD9F91131DBFA5B5D2CBDD2F369FDB8EE293F07E602
        4F023F3524FDCD15E07D810723E2529FA76438196F99298E8CEFD9310380730D
        676DFEB25758E7D4E486F485FCE9CD7E02508D8885923EEBBF5F95B4B7AB071D
        FE589603DD11B1DCFB902262496FD7CD1F4BEA6F3AFE51EBEE4B9FAD3D52CA4E
        756BF97DB87FA5E49EBD5238BB44F20F1FB5C2F540B5508F4A0F80AA733D9DA7
        EDCA6F2F937A59D4AB6B15E56852939AD4A42635E923A47F03E1F41F7BEC7CED
        5A0000000049454E44AE426082}
    end
  end
end
