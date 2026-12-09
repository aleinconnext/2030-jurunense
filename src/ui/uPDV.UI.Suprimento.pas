unit uPDV.UI.Suprimento;

{ Suprimento (O). O .dfm é o frmSuprimento (ufrmSuprimento) do 2030 convertido pelo tools/conversor-dfm (mesmos
  componentes, posições e fontes; moldura WinThor em azul Jurunense). A lógica está em uPDV.UI.ValorCaixa. }

interface

uses
  uPDV.UI.ValorCaixa;

type
  TFrmSuprimento = class(TFrmValorCaixa)
  protected
    class function TipoMovimento: string; override;
    class function Titulo: string; override;
    class function NomeOperacao: string; override;
  end;

implementation

{$R *.dfm}

class function TFrmSuprimento.TipoMovimento: string;
begin
  Result := 'U';
end;

class function TFrmSuprimento.Titulo: string;
begin
  Result := 'SUPRIMENTO';
end;

class function TFrmSuprimento.NomeOperacao: string;
begin
  Result := 'Suprimento';
end;

end.
