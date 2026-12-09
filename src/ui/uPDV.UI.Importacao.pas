unit uPDV.UI.Importacao;

{ F5 - Importação de Dados (frm20001 "Importação de Dados - 2001" do 2030). O .dfm é o frm20001 convertido
  pelo tools/conversor-dfm (mesmos componentes e posições; o GIF do TJvGIFAnimator virou TImage/TGIFImage).

  Como no 2030: a tela abre, o Timer1 dispara a carga (aqui um TTimer criado em código, o .dfm convertido não
  o traz) e o lblTabela mostra a carga em andamento ('Produto...', 'Produto (1234)'); no fim a tela fecha.
  O motor fica em uPDV.Repo.Importacao. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Imaging.GIFImg,
  uPDV.Tipos, uPDV.Conexoes, uPDV.Repo.Importacao;

type
  TFrmImportacao = class(TForm)
    Image1: TImage;
    Image2: TImage;
    lblNomeEmpresa: TLabel;
    Label1: TLabel;
    lblTabela: TLabel;
    gifProcessando: TImage;
  private
    FRepo: TRepoImportacao;
    FTimer: TTimer;
    FErros: string;
    procedure Timer1Timer(Sender: TObject);
    procedure MostrarProgresso(const ATexto: string);
  public
    { Abre a tela, roda as cargas pendentes e devolve os erros (vazio = tudo certo). }
    class function Executar(AConexoes: TConexoes; const AParametros: TParametrosPDV): string;
  end;

implementation

{$R *.dfm}

class function TFrmImportacao.Executar(AConexoes: TConexoes; const AParametros: TParametrosPDV): string;
var
  F: TFrmImportacao;
begin
  F := TFrmImportacao.Create(nil);
  try
    F.FRepo := TRepoImportacao.Create(AConexoes, AParametros);
    F.Caption := 'Importação de Dados - 2001';
    F.lblTabela.Caption := '';
    if F.gifProcessando.Picture.Graphic is TGIFImage then
      TGIFImage(F.gifProcessando.Picture.Graphic).Animate := True;
    F.FTimer := TTimer.Create(F);
    F.FTimer.Interval := 100;
    F.FTimer.OnTimer := F.Timer1Timer;
    F.ShowModal;
    Result := F.FErros;
  finally
    F.FRepo.Free;
    F.Free;
  end;
end;

procedure TFrmImportacao.MostrarProgresso(const ATexto: string);
begin
  lblTabela.Caption := ATexto;
  lblTabela.Update;
  Application.ProcessMessages;
end;

procedure TFrmImportacao.Timer1Timer(Sender: TObject);
begin
  FTimer.Enabled := False;
  Screen.Cursor := crHourGlass;
  try
    try
      FErros := FRepo.Importar(MostrarProgresso);
    except
      on E: Exception do
        FErros := E.Message;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  ModalResult := mrOk;
end;

end.
