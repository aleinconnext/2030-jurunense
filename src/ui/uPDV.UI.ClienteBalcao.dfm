object FrmClienteBalcao: TFrmClienteBalcao
  Left = 120
  Top = 252
  HelpContext = 1
  BorderIcons = [biSystemMenu, biMinimize, biMaximize, biHelp]
  BorderStyle = bsNone
  Caption = 'Dados Cliente Consumidor Final'
  ClientHeight = 230
  ClientWidth = 534
  Color = clBtnFace
  Font.Charset = ANSI_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Arial'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 15
  object WallpaperRotinaPC1: TPanel
    Left = 0
    Top = 0
    Width = 534
    Height = 230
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
      Width = 534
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
        Caption = 'Dados Cliente Consumidor Final'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -16
        Font.Name = 'Arial'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object btnFecharRotina: TSpeedButton
        Left = 504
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
    object Label4: TLabel
      Left = 346
      Top = 95
      Width = 35
      Height = 15
      Caption = 'Bairro'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label3: TLabel
      Left = 361
      Top = 141
      Width = 79
      Height = 15
      Caption = 'Insc. Estadual'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label1: TLabel
      Left = 225
      Top = 141
      Width = 56
      Height = 15
      Caption = 'CNPJ/CPF'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label2: TLabel
      Left = 7
      Top = 52
      Width = 73
      Height = 15
      Caption = 'Raz'#227'o Social'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label7: TLabel
      Left = 170
      Top = 141
      Width = 39
      Height = 15
      Caption = 'Estado'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label9: TLabel
      Left = 7
      Top = 141
      Width = 39
      Height = 15
      Caption = 'Cidade'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label10: TLabel
      Left = 7
      Top = 95
      Width = 54
      Height = 15
      Caption = 'Endere'#231'o'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Label8: TLabel
      Left = 358
      Top = 52
      Width = 138
      Height = 15
      Caption = 'ID do cliente Estrangeiro'
      Font.Charset = ANSI_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Arial'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object Panel2: TPanel
      Left = 8
      Top = 185
      Width = 520
      Height = 39
      TabOrder = 0
      object BtnConfirmar: TBitBtn
        Left = 293
        Top = 6
        Width = 99
        Height = 28
        Caption = 'Con&firmar'
        Glyph.Data = {
          F2010000424DF201000000000000760000002800000024000000130000000100
          0400000000007C01000000000000000000001000000000000000000000000000
          80000080000000808000800000008000800080800000C0C0C000808080000000
          FF0000FF000000FFFF00FF000000FF00FF00FFFF0000FFFFFF00333334433333
          3333333333388F3333333333000033334224333333333333338338F333333333
          0000333422224333333333333833338F33333333000033422222243333333333
          83333338F3333333000034222A22224333333338F33F33338F33333300003222
          A2A2224333333338F383F3338F33333300003A2A222A222433333338F8333F33
          38F33333000034A22222A22243333338833333F3338F333300004222A2222A22
          2433338F338F333F3338F3330000222A3A2224A22243338F3838F338F3338F33
          0000A2A333A2224A2224338F83338F338F3338F300003A33333A2224A2224338
          333338F338F3338F000033333333A2224A2243333333338F338F338F00003333
          33333A2224A2233333333338F338F83300003333333333A2224A333333333333
          8F338F33000033333333333A222433333333333338F338F30000333333333333
          A224333333333333338F38F300003333333333333A223333333333333338F8F3
          000033333333333333A3333333333333333383330000}
        NumGlyphs = 2
        TabOrder = 0
      end
      object BtnCancelar: TBitBtn
        Left = 412
        Top = 6
        Width = 99
        Height = 28
        Caption = '&Cancelar'
        Glyph.Data = {
          DE010000424DDE01000000000000760000002800000024000000120000000100
          0400000000006801000000000000000000001000000000000000000000000000
          80000080000000808000800000008000800080800000C0C0C000808080000000
          FF0000FF000000FFFF00FF000000FF00FF00FFFF0000FFFFFF00333333333333
          333333333333333333333333000033338833333333333333333F333333333333
          0000333911833333983333333388F333333F3333000033391118333911833333
          38F38F333F88F33300003339111183911118333338F338F3F8338F3300003333
          911118111118333338F3338F833338F3000033333911111111833333338F3338
          3333F8330000333333911111183333333338F333333F83330000333333311111
          8333333333338F3333383333000033333339111183333333333338F333833333
          00003333339111118333333333333833338F3333000033333911181118333333
          33338333338F333300003333911183911183333333383338F338F33300003333
          9118333911183333338F33838F338F33000033333913333391113333338FF833
          38F338F300003333333333333919333333388333338FFF830000333333333333
          3333333333333333333888330000333333333333333333333333333333333333
          0000}
        NumGlyphs = 2
        TabOrder = 1
      end
    end
    object DBEdit1: TEdit
      Left = 8
      Top = 68
      Width = 348
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 1
    end
    object DBEdit2: TEdit
      Left = 8
      Top = 111
      Width = 335
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 3
    end
    object DBEdit3: TEdit
      Left = 347
      Top = 111
      Width = 176
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 4
    end
    object DBEdit4: TEdit
      Left = 8
      Top = 157
      Width = 156
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 5
    end
    object DBEdit5: TEdit
      Left = 169
      Top = 157
      Width = 41
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 6
    end
    object DBEdit6: TEdit
      Left = 226
      Top = 156
      Width = 130
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 7
    end
    object DBEdit7: TEdit
      Left = 360
      Top = 156
      Width = 162
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 8
    end
    object DBEdit8: TEdit
      Left = 360
      Top = 68
      Width = 162
      Height = 23
      CharCase = ecUpperCase
      TabOrder = 2
    end
  end
  object pnMenuFiscal: TPanel
    Left = 11
    Top = 187
    Width = 143
    Height = 32
    BevelOuter = bvNone
    BorderStyle = bsSingle
    TabOrder = 1
    object Label5: TLabel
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
