object FrmSenhaADM: TFrmSenhaADM
  Left = 201
  Top = 222
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Configura'#231#227'o banco de dados'
  ClientHeight = 431
  ClientWidth = 375
  Color = 13115662
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Arial'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  TextHeight = 14
  object Label4: TLabel
    Left = 47
    Top = 16
    Width = 299
    Height = 20
    Caption = 'Conex'#227'o com banco de dados Oracle'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = [fsBold, fsUnderline]
    ParentFont = False
  end
  object Label5: TLabel
    Left = 16
    Top = 56
    Width = 137
    Height = 16
    Caption = 'String Conex'#227'o Oracle:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label6: TLabel
    Left = 16
    Top = 88
    Width = 174
    Height = 16
    Caption = 'Usu'#225'rio do Banco de Dados:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label7: TLabel
    Left = 146
    Top = 120
    Width = 42
    Height = 16
    Caption = 'Senha:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label3: TLabel
    Left = 16
    Top = 176
    Width = 256
    Height = 20
    Caption = 'Senha do usu'#225'rio ADM da 2030'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = [fsBold, fsUnderline]
    ParentFont = False
  end
  object Label8: TLabel
    Left = 16
    Top = 208
    Width = 75
    Height = 16
    Caption = 'Senha Atual:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label2: TLabel
    Left = 16
    Top = 240
    Width = 78
    Height = 16
    Caption = 'Nova Senha:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label1: TLabel
    Left = 16
    Top = 272
    Width = 138
    Height = 16
    Caption = 'Confirmar Nova Senha:'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object Label9: TLabel
    Left = 16
    Top = 312
    Width = 313
    Height = 20
    Caption = 'Diret'#243'rio de atualiza'#231#227'o da rotina 2030'
    Font.Charset = ANSI_CHARSET
    Font.Color = clWhite
    Font.Height = -16
    Font.Name = 'Arial'
    Font.Style = [fsBold, fsUnderline]
    ParentFont = False
  end
  object Label10: TLabel
    Left = 16
    Top = 368
    Width = 139
    Height = 16
    Caption = 'Exemplo: p:\rotina2030\'
    Font.Charset = ANSI_CHARSET
    Font.Color = 2030334
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
  end
  object edtStringBD: TEdit
    Left = 191
    Top = 52
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    TabOrder = 0
  end
  object edtUsuario: TEdit
    Left = 191
    Top = 84
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    TabOrder = 1
  end
  object edtsenhaBD: TEdit
    Left = 191
    Top = 116
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    PasswordChar = 'X'
    TabOrder = 2
  end
  object Button1: TButton
    Left = 128
    Top = 148
    Width = 108
    Height = 25
    Caption = 'Alterar tnsnames.ora'
    TabOrder = 3
  end
  object btnTesteConexao: TButton
    Left = 240
    Top = 148
    Width = 108
    Height = 25
    Caption = 'Testar Conex'#227'o'
    TabOrder = 4
  end
  object edtSenhaAtual: TEdit
    Left = 191
    Top = 204
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    PasswordChar = 'X'
    TabOrder = 5
  end
  object edSENHAADM: TEdit
    Left = 191
    Top = 236
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    PasswordChar = 'X'
    TabOrder = 6
  end
  object edtsenhaADM2: TEdit
    Left = 191
    Top = 268
    Width = 157
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    PasswordChar = 'X'
    TabOrder = 7
  end
  object edtDiretorioBIN: TEdit
    Left = 16
    Top = 340
    Width = 332
    Height = 24
    CharCase = ecUpperCase
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Arial'
    Font.Style = []
    ParentFont = False
    TabOrder = 8
  end
  object BitBtn1: TBitBtn
    Left = 150
    Top = 392
    Width = 96
    Height = 25
    Caption = 'OK'
    TabOrder = 9
  end
  object BitBtn2: TBitBtn
    Left = 252
    Top = 392
    Width = 96
    Height = 25
    Caption = 'Cancelar'
    TabOrder = 10
  end
end
