inherited FrmVendaAssistida: TFrmVendaAssistida
  Left = 486
  Top = 372
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption =
    'Consulta Pedidos de Venda Assistida - Pressione ESC ou R para sa' +
    'ir'
  ClientHeight = 625
  ClientWidth = 739
  Color = 13120014
  Font.Name = 'MS Sans Serif'
  KeyPreview = True
  Position = poScreenCenter
  DesignSize = (
    739
    625)
  PixelsPerInch = 96
  TextHeight = 13
  object lblNomeEmpresa: TLabel
    Left = 2
    Top = 1
    Width = 609
    Height = 23
    Caption =
      'Consulta Pedidos de Venda Assistida - Pressione ESC ou R para sa' +
      'ir'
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
  object BtnMinimizar: TSpeedButton
    Left = 659
    Top = 4
    Width = 23
    Height = 22
    Hint = 'Minimizar'
    Anchors = [akTop, akRight]
    Caption = '_'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
  end
  object btnFechar: TSpeedButton
    Left = 712
    Top = 4
    Width = 23
    Height = 22
    Hint = 'Fechar'
    Anchors = [akTop, akRight]
    Caption = 'X'
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
  end
  object sbCANCELAR: TSpeedButton
    Left = 555
    Top = 475
    Width = 156
    Height = 47
    Hint = 'U- Cancelar Venda'
    Anchors = [akRight, akBottom]
    Caption = 'U- Cancelar Venda'
    Enabled = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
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
  object sbDadosClienteBalcao: TSpeedButton
    Left = 711
    Top = 524
    Width = 26
    Height = 47
    Hint = 'Dados Cliente Balc'#227'o'
    Anchors = [akRight, akBottom]
    Caption = '&B'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clBlack
    Font.Height = -12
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
  object sbFINALIZAR: TSpeedButton
    Left = 555
    Top = 524
    Width = 156
    Height = 47
    Hint = 'F- Finalizar Venda'
    Anchors = [akRight, akBottom]
    Caption = 'F- Finalizar Venda'
    Enabled = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    Glyph.Data = {
      76050000424D7605000000000000360000002800000015000000150000000100
      180000000000400500000000000000000000000000000000000000FF0000FF00
      00FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF
      0000FF0000FF0000FF0000FF0000FF0000FF0000FF0000FF000000FF0000FF00
      00FF0000FF0000FF007B7B7B3939393939393939393939393939393939393939
      393939393939393939393939393939396B6B6B00FF0000FF000000FF0000FF00
      ADADAD3939393939394A4A4A4A4A4A4A4A4A3939393939392929292929290000
      000000000000000000000000000000005A5A5A00FF0000FF000000FF0000FF00
      3939396B6B6B393939CECECEADADADBDBDBDADADAD9C9C9C8C8C8C6B6B6B2929
      291818181818180000000000000000005A5A5A00FF0000FF000000FF0000FF00
      4A4A4A6B6B6B393939CECECE6B6B6B9C9C9CBDBDBDADADAD9C9C9C8C8C8C3939
      392929291818181818181818180000006B6B6B00FF0000FF000000FF0000FF00
      4A4A4A6B6B6B393939CECECE4A4A4A6B6B6BBDBDBDBDBDBDADADAD9C9C9C4A4A
      4A2929292929291818181818180000006B6B6B00FF0000FF000000FF0000FF00
      4A4A4A7B7B7B4A4A4ACECECE2929294A4A4ACECECECECECEBDBDBDADADAD5A5A
      5A2929292929291818182929291818186B6B6B00FF0000FF000000FF0000FF00
      4A4A4A7B7B7B4A4A4AE7E7E7DEDEDEDEDEDECECECEBDBDBDBDBDBDADADAD5A5A
      5A3939392929291818182929291818187B7B7B00FF0000FF000000FF0000FF00
      4A4A4A8C8C8C5A5A5A4A4A4A4A4A4A3939393939393939393939392929292929
      292929292929292929292929291818187B7B7B00FF0000FF000000FF0000FF00
      5A5A5A8C8C8C8C8C8C7B7B7B7B7B7B6B6B6B6B6B6B6B6B6B5A5A5A5A5A5A4A4A
      4A4A4A4A4A4A4A3939393939391818187B7B7B00FF0000FF000000FF0000FF00
      5A5A5A9C9C9C5A5A5A4A5A634A5A5A4A5A5A4A5A5A39525A394A5A394A5A394A
      5A394A5A2939423939393939392929298C8C8C00FF0000FF000000FF0000FF00
      5A5A5A9C9C9C4A5A5ABDEFFFBDEFFFADE7FFADE7FF9CDEFF9CDEFF8CDEFF8CDE
      FF7BD6FF63ADD62929294A4A4A2929298C8C8C00FF0000FF000000FF0000FF00
      5A5A5A9C9C9C5A5A5ACEEFFFBDEFFFBDEFFFADE7FFADE7FF9CDEFF9CDEFF8CDE
      FF8CDEFF6BB5D63939394A4A4A2929299C9C9C00FF0000FF000000FF0000FF00
      5A5A5AADADAD5A5A5ACEEFFFCEEFFFBDEFFFBDEFFFADE7FFADE7FF9CDEFF9CDE
      FF8CDEFF6BB5D63939394A4A4A2929299C9C9C00FF0000FF000000FF0000FF00
      6B6B6BADADAD5A5A5ADEF7FFCEF7FFCEEFFFBDEFFFBDEFFFADE7FFADE7FF9CDE
      FF9CDEFF7BB5D63939395A5A5A3939399C9C9C00FF0000FF000000FF0000FF00
      6B6B6BBDBDBD5A5A5AEFFFFFDEF7FFCEEFFFCEEFFFBDEFFFBDEFFFADE7FFADE7
      FF9CDEFF7BB5D64A4A4A5A5A5A393939ADADAD00FF0000FF000000FF0000FF00
      6B6B6BBDBDBD5A5A63EFFFFFEFFFFFDEF7FFCEEFFFCEEFFFBDEFFFBDEFFFADE7
      FFADE7FF8CBDD64A4A4A6B6B6B393939ADADAD00FF0000FF000000FF0000FF00
      6B6B6BBDBDBD6B6B6BFFFFFFEFFFFFDEF7FFDEF7FFCEEFFFCEEFFFBDEFFFBDEF
      FFADE7FF8CBDD64A4A4A6B6B6B4A4A4ABDBDBD00FF0000FF000000FF0000FF00
      5A5A5A6B6B6B4A4A4A7B84847B7B847B7B847B7B847B7B846B7B846B7B846B7B
      846B7B84526B733939394A4A4A5A5A5A00FF0000FF0000FF000000FF0000FF00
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
  object Label17: TLabel
    Left = 555
    Top = 339
    Width = 93
    Height = 23
    Anchors = [akRight, akBottom]
    Caption = 'Vl.Pago...:'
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
  object Label5: TLabel
    Left = 555
    Top = 411
    Width = 91
    Height = 23
    Anchors = [akRight, akBottom]
    Caption = 'Vl.Troco..:'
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
  object Label6: TLabel
    Left = 712
    Top = 386
    Width = 23
    Height = 19
    Anchors = [akRight, akBottom]
    Caption = '(P)'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -17
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
    Layout = tlCenter
  end
  object Label12: TLabel
    Left = 189
    Top = 341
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
    Left = 287
    Top = 343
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
  object Label22: TLabel
    Left = 126
    Top = 129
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
    Left = 310
    Top = 129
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
  object Label3: TLabel
    Left = 8
    Top = 30
    Width = 57
    Height = 15
    Caption = 'Nr. Pedido'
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
  object Label4: TLabel
    Left = 498
    Top = 29
    Width = 43
    Height = 15
    Caption = 'Per'#237'odo'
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
  object Label1: TLabel
    Left = 281
    Top = 266
    Width = 116
    Height = 15
    Anchors = [akRight, akBottom]
    Caption = 'Plano de Pagamento'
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
  object Label7: TLabel
    Left = 528
    Top = 266
    Width = 54
    Height = 15
    Anchors = [akRight, akBottom]
    Caption = 'Cobran'#231'a'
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
  object Label8: TLabel
    Left = 6
    Top = 266
    Width = 52
    Height = 15
    Anchors = [akLeft, akBottom]
    Caption = 'Vendedor'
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
  object lblAviso: TLabel
    Left = 6
    Top = 322
    Width = 701
    Height = 15
    Anchors = [akLeft, akBottom]
    Caption =
      ' *Lembrete: '#233' obrigat'#243'rio que esteja configurado  no ECF em TOTA' +
      'LIZADORES N'#195'O FISCAIS a opera'#231#227'o: 01- VENDA ASSISTIDA'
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
  object Label2: TLabel
    Left = 6
    Top = 306
    Width = 432
    Height = 15
    Anchors = [akLeft, akBottom]
    Caption =
      'Selecione o pedido na grade acima e pressione <ENTER> para inici' +
      'ar a venda'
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
  object Label15: TLabel
    Left = 6
    Top = 337
    Width = 125
    Height = 23
    Anchors = [akLeft, akBottom]
    Caption = 'Recebimentos'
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
  object btnMaximizar: TSpeedButton
    Left = 686
    Top = 4
    Width = 23
    Height = 22
    Hint = 'Minimizar'
    Anchors = [akTop, akRight]
    Flat = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = []
    Glyph.Data = {
      36040000424D3604000000000000360000002800000010000000100000000100
      2000000000000004000000000000000000000000000000000000000000000000
      00000000000000000000000000020000000A0000000F00000011000000110000
      0011000000110000001200000012000000110000000B00000003000000005D45
      3AFF5D4439FF5C4339FF0000000975492CC1A2663CFFA1653CFFA1653BFFA065
      3AFFA0643AFFA0643AFF9F6439FF9F6339FF724729C30000000B000000005F46
      3BFF00000000000000000000000CB1724DFFE9CA9CFFE9C89BFFE9C99AFFE9C8
      99FFE8C798FFE8C696FFE7C695FFE6C594FFAD6D48FF0000000F000000006048
      3DFF00000000000000000000000CB47650FFECCEA3FFE2BA83FFE3BA81FFE3B9
      81FFE2B880FFE2B87FFFE1B77FFFE9C99AFFB0704AFF0000000F000000020000
      000A0000000F000000110000001BB77A55FFEED2AAFFE5BE88FFE4BD87FFE4BD
      87FFE3BC85FFE4BB85FFE3BB84FFEBCDA2FFB2744EFF0000000E00000009774C
      2EC1A4683FFFA3683EFF9D633BFFB97E59FFF0D7B0FFE7C28EFFE6C18CFFE6C1
      8CFFE5C08BFFE5BF8AFFE5BF89FFEDD1A8FFB57852FF0000000D0000000CB87C
      58FFEBCFA4FFEBCEA4FFE4C89EFFBD835DFFF0DBB7FFE8C794FFEACB9BFFEBCD
      9DFFEACC9CFFEAC998FFE6C38FFFEED5AFFFB87C56FF0000000B0000000CBB80
      5BFFEDD3ACFFE5C18DFFE0BC87FFBF8762FFF3DFBFFFEED3A5FFEED3A6FFEED3
      A5FFEED2A4FFEDD2A4FFEDD1A2FFF1DBB8FFBB805BFF0000000A0000000BBE84
      61FFEFD7B2FFE8C592FFE2BF8EFFC28C65FFF6E6C9FFF0D8ADFFF0D7ACFFEFD6
      ACFFEFD6ABFFEFD6AAFFEED5AAFFF4E2C3FFBD855FFF000000090000000AC088
      65FFF1DCB8FFEAC998FFE4C493FFC5906AFFF8ECD4FFF8ECD4FFF8ECD3FFF8EC
      D3FFF8EBD3FFF8EBD2FFF8EAD2FFF8EAD1FFC18A63FF0000000700000008C48D
      68FFF3DEBFFFEBCD9EFFEACFA2FFD7AE86FFD2A37CFFD1A37CFFD1A27BFFD1A2
      7BFFD0A17AFFD0A079FFCF9F78FFCE9E77FF997558C10000000400000007C691
      6DFFF4E3C6FFF0D6ADFFEED6ACFFEDD4ABFFECD2A9FFEBD2A8FFEBD1A6FFF0DC
      BCFFBE8765FF0000000F0000000500000005000000030000000100000006C996
      70FFF7E8CDFFF1DBB2FFF1DAB1FFF0DAB1FFF0DAB0FFF0DAB0FFF0D8B0FFF5E5
      C9FFC48F6AFF000000090000000000000000664C42FF0000000000000005CC9A
      75FFF8EED7FFF9EED7FFF8EDD7FFF8EDD6FFF8EDD5FFF8ECD5FFF8ECD4FFF8EB
      D3FFC8946EFF000000070000000000000000674E43FF00000000000000039D79
      5DC0D2A47DFFD2A47DFFD2A47DFFD2A37DFFD2A37CFFD1A37CFFD1A27BFFD1A1
      7BFF9A785BC1000000046A5045FF695045FF694F44FF00000000000000010000
      0002000000030000000400000004000000040000000500000005000000050000
      0005000000030000000100000000000000000000000000000000}
    ParentFont = False
    ParentShowHint = False
    ShowHint = True
  end
  object lblMYSHOP: TLabel
    Left = 447
    Top = 129
    Width = 150
    Height = 15
    Caption = 'Y - Finalizar pedido MyShop'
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
  object lblNumFicha: TLabel
    Left = 8
    Top = 80
    Width = 48
    Height = 15
    Caption = 'Nr. Ficha'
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
    Visible = False
  end
  object Panel4: TPanel
    Left = 2
    Top = 573
    Width = 735
    Height = 27
    Color = clMenu
    TabOrder = 0
    object EdtMensagens: TEdit
      Left = 1
      Top = 1
      Width = 734
      Height = 24
      TabStop = False
      Color = clInfoBk
      Enabled = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clNavy
      Font.Height = -13
      Font.Name = 'MS Sans Serif'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 0
    end
  end
  object edVLPAGO: TEdit
    Left = 555
    Top = 365
    Width = 154
    Height = 37
    Margins.Left = 6
    Margins.Top = 0
    AutoSize = False
    BorderStyle = bsNone
    Color = clBtnFace
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    ParentFont = False
    TabOrder = 1
    Alignment = taRightJustify
    Text = ''
  end
  object edVLTROCO: TEdit
    Left = 555
    Top = 436
    Width = 155
    Height = 35
    Margins.Left = 7
    Margins.Top = 1
    TabStop = False
    Color = clBlack
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    Anchors = [akRight, akBottom]
    ParentFont = False
    ReadOnly = True
    TabOrder = 2
    Alignment = taRightJustify
    Text = ''
  end
  object CurrencyEdit1: TEdit
    Left = 555
    Top = 365
    Width = 154
    Height = 40
    Margins.Left = 7
    Margins.Top = 1
    TabStop = False
    AutoSize = False
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = []
    Anchors = [akRight, akBottom]
    ParentFont = False
    ReadOnly = True
    TabOrder = 3
    Alignment = taRightJustify
    Text = ''
  end
  object Panel2: TPanel
    Left = 0
    Top = 601
    Width = 739
    Height = 24
    Align = alBottom
    BevelInner = bvLowered
    TabOrder = 4
    object StatusBar1: TStatusBar
      Left = 2
      Top = 2
      Width = 735
      Height = 20
      Align = alClient
      Panels = <
        item
        Text = 'F1-D'
        Width = 57
        end
        item
        Text = 'F2-CHP'
        Width = 57
        end
        item
        Text = 'F3-CAR'
        Width = 57
        end
        item
        Text = 'F4-CHV'
        Width = 57
        end
        item
        Text = 'F5-TK'
        Width = 57
        end
        item
        Text = 'F6-BK'
        Width = 57
        end
        item
        Text = 'F7-NP'
        Width = 57
        end
        item
        Text = 'F8-Flex'#237'vel'
        Width = 70
        end
        item
        Text = 'F9-TEF'
        Width = 57
        end
        item
        Text = 'F10- CRED'
        Width = 68
        end
        item
        Text = 'F11- Forma Pagto Pedido'
        Width = 150
        end>
    end
  end
  object edtDATAINI: TDateTimePicker
    Left = 498
    Top = 46
    Width = 113
    Height = 24
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 5
  end
  object edtDATAFIM: TDateTimePicker
    Left = 618
    Top = 46
    Width = 113
    Height = 24
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 6
  end
  object BtnLocalizar: TBitBtn
    Left = 649
    Top = 76
    Width = 82
    Height = 24
    Caption = 'L-Localizar'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 7
  end
  object fnpNUMPED: TEdit
    Left = 8
    Top = 47
    Width = 126
    Height = 24
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 8
    Alignment = taRightJustify
    NumbersOnly = True
    Text = ''
  end
  object dbGridPedido: TStringGrid
    Left = 3
    Top = 150
    Width = 733
    Height = 116
    Anchors = [akLeft, akTop, akRight, akBottom]
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 9
    ColCount = 16
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
  end
  object DBEdit2: TEdit
    Left = 6
    Top = 282
    Width = 48
    Height = 24
    TabStop = False
    Anchors = [akLeft, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 10
  end
  object DBEdit4: TEdit
    Left = 54
    Top = 282
    Width = 225
    Height = 24
    TabStop = False
    Anchors = [akLeft, akRight, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 11
  end
  object DBEdit1: TEdit
    Left = 280
    Top = 282
    Width = 48
    Height = 24
    TabStop = False
    Anchors = [akRight, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 12
  end
  object DBEdit3: TEdit
    Left = 328
    Top = 282
    Width = 200
    Height = 24
    TabStop = False
    Anchors = [akRight, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 13
  end
  object DBEdit6: TEdit
    Left = 529
    Top = 282
    Width = 42
    Height = 24
    TabStop = False
    Anchors = [akRight, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 14
  end
  object DBEdit5: TEdit
    Left = 571
    Top = 282
    Width = 162
    Height = 24
    TabStop = False
    Anchors = [akRight, akBottom]
    Color = clBtnFace
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ParentShowHint = False
    ReadOnly = True
    ShowHint = False
    TabOrder = 15
  end
  object btnVALIDAR_RI: TBitBtn
    Left = 141
    Top = 77
    Width = 175
    Height = 23
    BiDiMode = bdLeftToRight
    Caption = 'V- Validar Retirada Imediata'
    Enabled = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentBiDiMode = False
    ParentFont = False
    TabOrder = 16
  end
  object btnMODIFICARPEDIDO: TBitBtn
    Left = 498
    Top = 100
    Width = 233
    Height = 23
    Caption = 'M-Inserir / Modificar Itens'
    TabOrder = 17
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object btnFormaPagtoPedido: TBitBtn
    Left = 141
    Top = 100
    Width = 175
    Height = 23
    Caption = 'O-Consulta Forma pgto pedido'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 18
  end
  object DBGrid1: TStringGrid
    Left = 3
    Top = 366
    Width = 550
    Height = 204
    TabStop = False
    Anchors = [akLeft, akRight, akBottom]
    BorderStyle = bsNone
    Color = clBtnFace
    Font.Charset = ANSI_CHARSET
    Font.Color = clBlack
    Font.Height = -24
    Font.Name = 'Times New Roman'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 19
    ColCount = 4
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
    DefaultRowHeight = 30
  end
  object btnAlterarLote: TBitBtn
    Left = 316
    Top = 100
    Width = 175
    Height = 23
    Caption = 'T-Alterar informa'#231#245'es do Lote'
    Enabled = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 20
  end
  object btnVisualizarItens: TBitBtn
    Left = 316
    Top = 77
    Width = 175
    Height = 23
    Caption = 'I-Visualizar itens do pedido'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 21
  end
  object btnAcionarTelaTouch: TBitBtn
    Left = 498
    Top = 76
    Width = 151
    Height = 24
    Caption = 'H-Acionar Painel Touch'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
    TabOrder = 22
  end
  object lblCliente: TLabel
    Left = 141
    Top = 28
    Width = 39
    Height = 15
    Caption = 'Cliente'
    Color = clWhite
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWhite
    Font.Height = -12
    Font.Name = 'Arial'
    Font.Style = []
    ParentColor = False
    ParentFont = False
    Transparent = True
  end
  object edtCliente: TEdit
    Left = 141
    Top = 46
    Width = 73
    Height = 24
    Hint = 'Pressione a tecla CTRL + F3 para inicar a pesquisa.'
    ParentShowHint = False
    ShowHint = True
    Alignment = taRightJustify
    NumbersOnly = True
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    TabOrder = 24
    TextHint = 'C'#243'digo'
    Text = ''
  end
  object btnPesqCliente: TSpeedButton
    Left = 216
    Top = 47
    Width = 25
    Height = 22
    Hint = 'Pressione aqui para iniciar a pesquisa'
    Caption = '...'
    ParentShowHint = False
    ShowHint = True
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -15
    Font.Name = 'MS Sans Serif'
    Font.Style = []
    ParentFont = False
  end
  object edtClienteNome: TEdit
    Left = 241
    Top = 46
    Width = 250
    Height = 24
    TabStop = False
    Color = clInactiveCaption
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clInactiveCaptionText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    TabOrder = 26
    Text = ''
  end
  object edtNumFicha: TEdit
    Left = 8
    Top = 99
    Width = 126
    Height = 24
    Alignment = taRightJustify
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Tahoma'
    Font.Style = []
    NumbersOnly = True
    ParentFont = False
    TabOrder = 27
    Text = '0'
  end
  object PopupMenu1: TPopupMenu
    Left = 670
    Top = 201
    object ModificarPedido1: TMenuItem
      Caption = 'Modificar Pedido'
    end
    object LiberarParaModificar1: TMenuItem
      Caption = 'Liberar Pedido Para Modificar'
    end
  end
end
