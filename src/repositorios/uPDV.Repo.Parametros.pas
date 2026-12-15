unit uPDV.Repo.Parametros;

{ Lê PARAMETRO (Firebird local, 1 linha) para TParametrosPDV. }

interface

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client, uPDV.Tipos, uPDV.Conexoes;

type
  TRepoParametros = class
  private
    FConexoes: TConexoes;
  public
    constructor Create(AConexoes: TConexoes);
    function Carregar: TParametrosPDV;
  end;

implementation

const
  SQL_PARAMETRO =
    'SELECT CODFILIAL, NUMCX, NUMCXFISCAL, SERIE, ESTADO, EMPRESA, CPFCNPJ, IE, ' +
    '       CONTROLARABERTURACX, CONSUMIDORFINAL, CODVENDEDOR, TIPODETEF, ' +
    '       AMBIENTE, TIPOIMPNFCE, USAVENDAASSISTIDA, VALIDARRI, PAINELTOUCH, CODCONTCLI, ' +
    '       CANCELARITEM, CANCELARVENDA, ULTIMOCUPOMTV8, ' +
    '       CODIBGECIDADE, ENDERECO, NUMERO, BAIRRO, CIDADE, CEP, TELEFONE, REGIME ' +
    '  FROM PARAMETRO';

function Sim(F: TField): Boolean;
begin
  Result := (not F.IsNull) and (UpperCase(Trim(F.AsString)) = 'S');
end;

constructor TRepoParametros.Create(AConexoes: TConexoes);
begin
  inherited Create;
  FConexoes := AConexoes;
end;

function TRepoParametros.Carregar: TParametrosPDV;
var
  Q: TFDQuery;
begin
  Q := FConexoes.NovaQueryLocal;
  try
    Q.SQL.Text := SQL_PARAMETRO;
    Q.Open;
    if Q.IsEmpty then
      raise EPDVErro.Create('A tabela PARAMETRO do banco local está vazia.');

    Result.CodFilial           := Trim(Q.FieldByName('CODFILIAL').AsString);
    Result.NumCx               := Q.FieldByName('NUMCX').AsInteger;
    Result.NumCxFiscal         := Q.FieldByName('NUMCXFISCAL').AsInteger;
    Result.Serie               := Trim(Q.FieldByName('SERIE').AsString);
    Result.Estado              := Trim(Q.FieldByName('ESTADO').AsString);
    Result.Empresa             := Trim(Q.FieldByName('EMPRESA').AsString);
    Result.CpfCnpj             := Trim(Q.FieldByName('CPFCNPJ').AsString);
    Result.IE                  := Trim(Q.FieldByName('IE').AsString);
    Result.ControlarAberturaCx := Sim(Q.FieldByName('CONTROLARABERTURACX'));
    Result.ConsumidorFinal     := Q.FieldByName('CONSUMIDORFINAL').AsInteger;
    Result.CodVendedor         := Q.FieldByName('CODVENDEDOR').AsInteger;
    Result.TipoDeTef           := Trim(Q.FieldByName('TIPODETEF').AsString);
    Result.AmbienteNFCe        := Trim(Q.FieldByName('AMBIENTE').AsString);
    Result.TipoImpNFCe         := Trim(Q.FieldByName('TIPOIMPNFCE').AsString);
    Result.UsaVendaAssistida   := Sim(Q.FieldByName('USAVENDAASSISTIDA'));
    Result.ValidarRI           := Sim(Q.FieldByName('VALIDARRI'));
    Result.PainelTouch         := Sim(Q.FieldByName('PAINELTOUCH'));
    Result.CodContCli          := Q.FieldByName('CODCONTCLI').AsInteger;
    if Result.CodContCli <= 0 then
      Result.CodContCli := 101; // valor gravado pelo 2030 na venda conferida (NFSAID 128556)
    Result.CancelarItem        := UpperCase(Trim(Q.FieldByName('CANCELARITEM').AsString));
    if Result.CancelarItem = '' then
      Result.CancelarItem := 'S';
    Result.CancelarVenda       := UpperCase(Trim(Q.FieldByName('CANCELARVENDA').AsString));
    if Result.CancelarVenda = '' then
      Result.CancelarVenda := 'S';
    Result.UltimoCupomTV8      := UpperCase(Trim(Q.FieldByName('ULTIMOCUPOMTV8').AsString));
    if Result.UltimoCupomTV8 = '' then
      Result.UltimoCupomTV8 := 'N';
    Result.CodIbgeCidade       := Q.FieldByName('CODIBGECIDADE').AsInteger;
    Result.Endereco            := Trim(Q.FieldByName('ENDERECO').AsString);
    Result.Numero              := Trim(Q.FieldByName('NUMERO').AsString);
    Result.Bairro              := Trim(Q.FieldByName('BAIRRO').AsString);
    Result.Cidade              := Trim(Q.FieldByName('CIDADE').AsString);
    Result.Cep                 := Trim(Q.FieldByName('CEP').AsString);
    Result.Telefone            := Trim(Q.FieldByName('TELEFONE').AsString);
    Result.Regime              := UpperCase(Trim(Q.FieldByName('REGIME').AsString));
  finally
    Q.Free;
  end;
end;

end.
