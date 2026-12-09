unit uPDV.UI.Sangria;

{ Sangria (J). O .dfm é o frmSangria (ufrmSangria) do 2030 convertido pelo tools/conversor-dfm (mesmos
  componentes, posições e fontes; moldura WinThor em azul Jurunense). A lógica está em uPDV.UI.ValorCaixa. }

interface

uses
  uPDV.UI.ValorCaixa;

type
  TFrmSangria = class(TFrmValorCaixa)
  protected
    class function TipoMovimento: string; override;
    class function Titulo: string; override;
    class function NomeOperacao: string; override;
  end;

implementation

{$R *.dfm}

class function TFrmSangria.TipoMovimento: string;
begin
  Result := 'A';
end;

class function TFrmSangria.Titulo: string;
begin
  Result := 'SANGRIA';
end;

class function TFrmSangria.NomeOperacao: string;
begin
  Result := 'Sangria';
end;

end.
