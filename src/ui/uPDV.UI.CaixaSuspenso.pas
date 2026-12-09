unit uPDV.UI.CaixaSuspenso;

{ T - Suspender (Tfrm00001.Suspender1Click). O .dfm é o frm00800 (Unt00800, "Caixa Suspenso") do 2030
  convertido pelo tools/conversor-dfm: mesmos componentes, posições e fontes; a moldura WinThor virou a faixa
  de título em azul Jurunense e o TSecretPanel (RxLib, texto rolando) virou TPanel + TLabel (lblSecret),
  rolado aqui por um TTimer.

  Como no 2030 (fontes\analise\Unt00800.asm.txt):
    - o caixa fica bloqueado com "Por Favor, Aguarde / Dentro de instantes iremos lhe Atender / Obrigado";
    - Enter em edSENHA: se a senha for a do operador logado (EMPREGADO.SENHA, a mesma do login), libera;
      senão 'Senha não Confere' e continua bloqueado;
    - a tela não fecha de outro jeito (no 2030 o FormClose aborta enquanto a senha não conferir).
  O 2030 também aceitava uma segunda senha guardada no frm00001 (campo privado sem nome no binário);
  ela não foi reproduzida. Ver docs/OPERACAO-CAIXA.md. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  uPDV.UI.Tema;

type
  TConfereSenha = reference to function(const ASenha: string): Boolean;

  TFrmCaixaSuspenso = class(TForm)
    WallpaperRotinaPC1: TPanel;
    pnTituloRotina: TPanel;
    lblTituloRotina: TLabel;
    btnFecharRotina: TSpeedButton;
    Panel1: TPanel;
    Label2: TLabel;
    edSENHA: TEdit;
    SecretPanel1: TPanel;
    lblSecret: TLabel;
    pnMenuFiscal: TPanel;
    Label3: TLabel;
    Label5: TLabel;
  private
    FConfere: TConfereSenha;
    FLiberado: Boolean;     // vbFECHA do 2030
    FRolagem: TTimer;
    procedure edSENHAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormShow(Sender: TObject);
    procedure btnFecharRotinaClick(Sender: TObject);
    procedure RolagemTimer(Sender: TObject);
  public
    class procedure Executar(const AConfere: TConfereSenha);
  end;

implementation

{$R *.dfm}

class procedure TFrmCaixaSuspenso.Executar(const AConfere: TConfereSenha);
var
  F: TFrmCaixaSuspenso;
begin
  F := TFrmCaixaSuspenso.Create(Application);
  try
    F.FConfere := AConfere;
    F.edSENHA.OnKeyDown := F.edSENHAKeyDown;
    F.OnCloseQuery := F.FormCloseQuery;
    F.OnShow := F.FormShow;
    F.btnFecharRotina.OnClick := F.btnFecharRotinaClick;
    { Como no 2030: Copy(Caption, 4, 3) + ' - Caixa Suspenso' (a tela não tem borda; não aparece). }
    F.Caption := Copy(F.Caption, 4, 3) + ' - Caixa Suspenso';
    F.FRolagem := TTimer.Create(F);
    F.FRolagem.Interval := 40;
    F.FRolagem.OnTimer := F.RolagemTimer;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

procedure TFrmCaixaSuspenso.FormShow(Sender: TObject);
begin
  lblSecret.Top := SecretPanel1.Height;
  FRolagem.Enabled := True;     // SecretPanel1.Active := True
  ActiveControl := edSENHA;
end;

procedure TFrmCaixaSuspenso.RolagemTimer(Sender: TObject);
begin
  { Rolagem para cima, em ciclo (TSecretPanel com Cycled = True). }
  lblSecret.Top := lblSecret.Top - 1;
  if lblSecret.Top + lblSecret.Height < 0 then
    lblSecret.Top := SecretPanel1.Height;
end;

procedure TFrmCaixaSuspenso.edSENHAKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
    Exit;
  Key := 0;
  if Assigned(FConfere) and FConfere(edSENHA.Text) then
  begin
    FLiberado := True;
    FRolagem.Enabled := False;   // SecretPanel1.Active := False
    ModalResult := mrOk;
  end
  else
    MensagemInforma('Senha não Confere');
end;

procedure TFrmCaixaSuspenso.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FLiberado;
end;

procedure TFrmCaixaSuspenso.btnFecharRotinaClick(Sender: TObject);
begin
  Close;   // só fecha depois da senha (FormCloseQuery)
end;

end.
