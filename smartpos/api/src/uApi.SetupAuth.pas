unit uApi.SetupAuth;

(* Login do painel /setup: usuário e senha do WinThor e permissão na rotina 551.

   Senha: mesma regra de P_PC_VERIFICA_SENHA (DECRYPT de PCEMPR.SENHABD com USUARIOBD).
   Permissão: PCCONTRO.CODUSUARIO = MATRICULA, CODROTINA = 551, ACESSO = 'S' (rotina 530).
   Token: HMAC SETUP:<matricula> (uApi.Seguranca), vale 1 dia. *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  uPDV.Config, uPDV.Conexoes, uApi.Config, uApi.Seguranca, uApi.CaixasWinThor;

const
  CODROTINA_SETUP_POS = 551;

type
  TSessaoSetup = record
    Matricula: Integer;
    Usuario: string;
    Nome: string;
    Token: string;
  end;

function LoginSetupWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const AUsuario, ASenha: string): TSessaoSetup;
{ Matrícula do token SETUP:, ou 0 se inválido/vencido. }
function MatriculaDoTokenSetup(const AToken, ASegredo: string): Integer;
function JsonSessaoSetup(const ASessao: TSessaoSetup): TJSONObject;
{ Filiais do WinThor (PCFILIAL) com a quantidade de caixas do PCCAIXA. }
function JsonFiliaisSetup(AConfigPDV: TPDVConfig): TJSONObject;
{ Consulta da rotina 535 da filial: emitente, certificado/CSC e Payment Hub.
  Só SELECT. Senha, CSC, client secret e o BLOB do A1 não saem no JSON. }
function JsonConfig535Filial(AConfigPDV: TPDVConfig; const ACodFilial: string): TJSONObject;
function FilialExisteWinThor(AConfigPDV: TPDVConfig; const ACodFilial: string): Boolean;
function FilialPermitidaSetup(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const ACodFilial: string): Boolean;

implementation

uses
  Data.DB;

function MatriculaDoTokenSetup(const AToken, ASegredo: string): Integer;
var
  Id: string;
begin
  Result := 0;
  Id := ValidarToken(AToken, ASegredo);
  if not Id.StartsWith('SETUP:') then
    Exit;
  Result := StrToIntDef(Copy(Id, 7, MaxInt), 0);
end;

function JsonSessaoSetup(const ASessao: TSessaoSetup): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('token', ASessao.Token);
  Result.AddPair('matricula', TJSONNumber.Create(ASessao.Matricula));
  Result.AddPair('usuario', ASessao.Usuario);
  Result.AddPair('nome', ASessao.Nome);
  Result.AddPair('codRotina', TJSONNumber.Create(CODROTINA_SETUP_POS));
end;

function LoginSetupWinThor(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const AUsuario, ASenha: string): TSessaoSetup;
var
  C: TConexoes;
  Q: TFDQuery;
  Usuario: string;
begin
  Result := Default(TSessaoSetup);
  Usuario := Trim(AUsuario);
  if (Usuario = '') or (Trim(ASenha) = '') then
    raise Exception.Create('Informe usuario e senha do WinThor.');

  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;

    Q := C.NovaQueryWinThor;
    try
      { Espelha P_PC_VERIFICA_SENHA: decrypt(SENHABD, upper(usuario)) = senha digitada. }
      Q.SQL.Text :=
        'SELECT MATRICULA, NVL(NOME_GUERRA, NOME) NOME ' +
        '  FROM PCEMPR ' +
        ' WHERE LTRIM(RTRIM(UPPER(USUARIOBD))) = LTRIM(RTRIM(UPPER(:U))) ' +
        '   AND NVL(SITUACAO, ''A'') = ''A'' ' +
        '   AND DECRYPT(SENHABD, LTRIM(RTRIM(UPPER(:U2)))) = :S';
      Q.ParamByName('U').AsString := Usuario;
      Q.ParamByName('U2').AsString := Usuario;
      Q.ParamByName('S').AsString := Trim(ASenha);
      Q.Open;
      if Q.IsEmpty then
        raise Exception.Create('Usuario ou senha do WinThor invalidos.');
      Result.Matricula := Q.FieldByName('MATRICULA').AsInteger;
      Result.Nome := Trim(Q.FieldByName('NOME').AsString);
      Result.Usuario := UpperCase(Usuario);

      Q.Close;
      Q.SQL.Text :=
        'SELECT ACESSO FROM PCCONTRO ' +
        ' WHERE CODUSUARIO = :M AND CODROTINA = :R AND ACESSO = ''S''';
      Q.ParamByName('M').AsInteger := Result.Matricula;
      Q.ParamByName('R').AsInteger := CODROTINA_SETUP_POS;
      Q.Open;
      if Q.IsEmpty then
        raise Exception.CreateFmt(
          'Sem permissao na rotina %d. Libere o acesso na rotina 530 do WinThor (PCCONTRO).',
          [CODROTINA_SETUP_POS]);

      Result.Token := GerarToken('SETUP:' + IntToStr(Result.Matricula), AConfigApi.Segredo, 1);
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function JsonFiliaisSetup(AConfigPDV: TPDVConfig): TJSONObject;
var
  C: TConexoes;
  Q: TFDQuery;
  Arr: TJSONArray;
  O: TJSONObject;
  Cod, Nome: string;
  Contagem: TDictionary<string, Integer>;
  Qtd: Integer;
begin
  Result := TJSONObject.Create;
  Arr := TJSONArray.Create;
  Result.AddPair('filiais', Arr);
  Contagem := TDictionary<string, Integer>.Create;
  try
    ContarCaixasPCCAIXA(AConfigPDV, Contagem);

    C := TConexoes.Create(AConfigPDV);
    try
      try
        C.ConectarWinThor;
      except
        on E: Exception do
          raise Exception.Create('WinThor indisponivel: ' + E.Message);
      end;
      Q := C.NovaQueryWinThor;
      try
        Q.SQL.Text :=
          'SELECT CODIGO, NVL(FANTASIA, RAZAOSOCIAL) NOME, CIDADE, UF ' +
          '  FROM PCFILIAL ' +
          ' WHERE CODIGO <> ''99'' ' +
          ' ORDER BY CASE WHEN REGEXP_LIKE(TRIM(CODIGO), ''^[0-9]+$'') ' +
          ' THEN TO_NUMBER(CODIGO) ELSE 99999 END, CODIGO';
        Q.Open;
        while not Q.Eof do
        begin
          Cod := Trim(Q.FieldByName('CODIGO').AsString);
          Nome := Trim(Q.FieldByName('NOME').AsString);
          if not Contagem.TryGetValue(Cod, Qtd) then
            Qtd := 0;
          O := TJSONObject.Create;
          O.AddPair('codigo', Cod);
          O.AddPair('nome', Nome);
          O.AddPair('cidade', Trim(Q.FieldByName('CIDADE').AsString));
          O.AddPair('uf', Trim(Q.FieldByName('UF').AsString));
          O.AddPair('caixas', TJSONNumber.Create(Qtd));
          Arr.AddElement(O);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    finally
      C.Free;
    end;
  finally
    Contagem.Free;
  end;
end;

function CampoQ(Q: TFDQuery; const ANome: string): string;
begin
  if Q.FindField(ANome) = nil then
    Result := ''
  else
    Result := Trim(Q.FieldByName(ANome).AsString);
end;

function FlagSim(const AValor: string): Boolean;
begin
  Result := SameText(Trim(AValor), 'S');
end;

function TextoPreenchido(const AValor: string): Boolean;
begin
  Result := Trim(AValor) <> '';
end;

function PareceUrl(const AValor: string): Boolean;
var
  V: string;
begin
  V := LowerCase(Trim(AValor));
  Result := V.StartsWith('http://') or V.StartsWith('https://');
end;

function NovoCampo535(const ANome, ARotulo, AValor: string; ASegredo, APreenchido: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('nome', ANome);
  Result.AddPair('rotulo', ARotulo);
  Result.AddPair('segredo', TJSONBool.Create(ASegredo));
  Result.AddPair('preenchido', TJSONBool.Create(APreenchido));
  if ASegredo then
    Result.AddPair('valor', '')
  else
    Result.AddPair('valor', AValor);
end;

procedure AddCampo535(ACampos: TJSONArray; const ANome, ARotulo, AValor: string);
begin
  ACampos.AddElement(NovoCampo535(ANome, ARotulo, AValor, False, TextoPreenchido(AValor)));
end;

procedure AddSegredo535(ACampos: TJSONArray; const ANome, ARotulo: string; APreenchido: Boolean);
begin
  ACampos.AddElement(NovoCampo535(ANome, ARotulo, '', True, APreenchido));
end;

function NovoGrupo535(const AId, ATitulo: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AId);
  Result.AddPair('titulo', ATitulo);
  Result.AddPair('campos', TJSONArray.Create);
end;

function CamposDoGrupo535(AGrupo: TJSONObject): TJSONArray;
begin
  Result := AGrupo.GetValue('campos') as TJSONArray;
end;

function LerParamFilial(AConexao: TConexoes; const AChave: string; out AValor: string): Boolean;
var
  Qp: TFDQuery;
begin
  Result := False;
  AValor := '';
  Qp := AConexao.NovaQueryWinThor;
  try
    try
      Qp.SQL.Text := 'SELECT PARAMFILIAL.OBTERCOMOVARCHAR2(:C) VALOR FROM DUAL';
      Qp.ParamByName('C').AsString := AChave;
      Qp.Open;
      AValor := Trim(Qp.FieldByName('VALOR').AsString);
      Result := True;
    except
      AValor := '';
    end;
  finally
    Qp.Free;
  end;
end;

function JsonConfig535Filial(AConfigPDV: TPDVConfig; const ACodFilial: string): TJSONObject;
const
  SQL_FILIAL =
    'SELECT F.CODIGO, NVL(F.FANTASIA, F.RAZAOSOCIAL) NOME, F.RAZAOSOCIAL, F.FANTASIA, ' +
    '       F.CGC, F.IE, F.ENDERECO, F.BAIRRO, F.CIDADE, F.UF, F.CEP, F.TELEFONE, ' +
    '       TO_CHAR(F.CODMUN) CODMUN, ' +
    '       DECODE(NVL(F.OPTANTESIMPLESNAC, ''N''), ''S'', ''1'', ''3'') REGIME, ' +
    '       F.AMBIENTE, ' +
    '       CASE WHEN F.CERTIFICADOA1 IS NULL THEN ''N'' ' +
    '            WHEN NVL(DBMS_LOB.GETLENGTH(F.CERTIFICADOA1), 0) = 0 THEN ''N'' ' +
    '            ELSE ''S'' END TEMCERTIFICADO, ' +
    '       CASE WHEN F.SENHACERTIFICADO IS NULL THEN ''N'' ELSE ''S'' END TEMSENHACERT, ' +
    '       F.IDTOKENCERTIFICADOA1, ' +
    '       CASE WHEN TRIM(F.TOKENCERTIFICADOA1) IS NULL THEN ''N'' ELSE ''S'' END TEMCSC, ' +
    '       DECODE(NVL(F.VERSAOLAYOUTNFCE, ''4.00''), ''3.10'', ''4.00'', ' +
    '              NVL(F.VERSAOLAYOUTNFCE, ''4.00'')) VERSAOLAYOUTNFCE, ' +
    '       DECODE(NVL(F.VERSAOQRCODE, ''2.0''), ''1.0'', ''2.0'', ' +
    '              NVL(F.VERSAOQRCODE, ''2.0'')) VERSAOQRCODE, ' +
    '       NVL(F.UTILIZAPAYMENTHUB, ''N'') UTILIZAPAYMENTHUB, ' +
    '       F.HUBUSERNAME, ' +
    '       CASE WHEN F.HUBPASSWORD IS NULL OR F.HUBPASSWORD = ''"'' THEN ''N'' ELSE ''S'' END TEMSENHAHUB, ' +
    '       F.HUBTOKEN, NVL(F.HUBAPI, '''') HUBAPI ' +
    '  FROM PCFILIAL F ' +
    ' WHERE F.CODIGO = :C';
var
  C: TConexoes;
  Q: TFDQuery;
  Grupos, Pendencias: TJSONArray;
  Emitente, Certificado, Hub: TJSONObject;
  Cod, Nome, TokenHub, UrlHub, ClientId, ClientSecret, BaseUrl, UsuarioHub: string;
  CodigoFilial, Razao, Fantasia, Cgc, Ie, Endereco, Bairro, Cidade, Uf, Cep, Telefone: string;
  CodMun, Regime, Ambiente, TipoImp, IdToken, VersaoLayout, VersaoQr, UtilizaHub, HubApi, Vincula: string;
  TemCert, TemSenhaCert, TemCsc, TemSenhaHub, TemTokenHub, TemClientSecret: Boolean;
  HubPronto, CertPronto, ParamFalhou: Boolean;
begin
  Result := nil;
  Cod := Trim(ACodFilial);
  if Cod = '' then
    Exit;

  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text := SQL_FILIAL;
      Q.ParamByName('C').AsString := Cod;
      Q.Open;
      if Q.IsEmpty then
        Exit;

      CodigoFilial := CampoQ(Q, 'CODIGO');
      Nome := CampoQ(Q, 'NOME');
      Razao := CampoQ(Q, 'RAZAOSOCIAL');
      Fantasia := CampoQ(Q, 'FANTASIA');
      Cgc := CampoQ(Q, 'CGC');
      Ie := CampoQ(Q, 'IE');
      Endereco := CampoQ(Q, 'ENDERECO');
      Bairro := CampoQ(Q, 'BAIRRO');
      Cidade := CampoQ(Q, 'CIDADE');
      Uf := CampoQ(Q, 'UF');
      Cep := CampoQ(Q, 'CEP');
      Telefone := CampoQ(Q, 'TELEFONE');
      CodMun := CampoQ(Q, 'CODMUN');
      Regime := CampoQ(Q, 'REGIME');
      Ambiente := CampoQ(Q, 'AMBIENTE');
      TemCert := FlagSim(CampoQ(Q, 'TEMCERTIFICADO'));
      TemSenhaCert := FlagSim(CampoQ(Q, 'TEMSENHACERT'));
      IdToken := CampoQ(Q, 'IDTOKENCERTIFICADOA1');
      TemCsc := FlagSim(CampoQ(Q, 'TEMCSC'));
      VersaoLayout := CampoQ(Q, 'VERSAOLAYOUTNFCE');
      VersaoQr := CampoQ(Q, 'VERSAOQRCODE');
      UtilizaHub := CampoQ(Q, 'UTILIZAPAYMENTHUB');
      UsuarioHub := CampoQ(Q, 'HUBUSERNAME');
      TemSenhaHub := FlagSim(CampoQ(Q, 'TEMSENHAHUB'));
      TokenHub := CampoQ(Q, 'HUBTOKEN');
      HubApi := CampoQ(Q, 'HUBAPI');
      Q.Close;

      { PARAMFILIAL.OBTERCOMOVARCHAR2 levanta ORA-20102 se a chave não existe.
        Cada chave é lida à parte para a URL e o client do Hub continuarem visíveis. }
      ParamFalhou := False;
      if LerParamFilial(C, 'REGIME', TipoImp) and TextoPreenchido(TipoImp) then
        Regime := TipoImp;
      if not TextoPreenchido(Ambiente) then
      begin
        if not LerParamFilial(C, 'AMBIENTE', Ambiente) then
          ParamFalhou := True;
      end;
      if not LerParamFilial(C, 'TIPOIMPNFCE', TipoImp) then
      begin
        TipoImp := '';
        ParamFalhou := True;
      end;
      if not LerParamFilial(C, 'HUBCLIENTID', ClientId) then
      begin
        ClientId := '';
        ParamFalhou := True;
      end;
      if not LerParamFilial(C, 'HUBCLIENTSECRET', ClientSecret) then
      begin
        ClientSecret := '';
        ParamFalhou := True;
      end;
      if not LerParamFilial(C, 'HUBBASEURL', BaseUrl) then
      begin
        BaseUrl := '';
        ParamFalhou := True;
      end;
      if not LerParamFilial(C, 'VINCULAPAGTONFE', Vincula) then
      begin
        Vincula := 'N';
        ParamFalhou := True;
      end;

      TemTokenHub := TextoPreenchido(TokenHub);
      TemClientSecret := TextoPreenchido(ClientSecret);
      ClientSecret := '';
      UrlHub := '';
      if PareceUrl(TokenHub) then
        UrlHub := TokenHub;
      TokenHub := '';

      HubPronto := FlagSim(UtilizaHub) and TextoPreenchido(BaseUrl) and
        TextoPreenchido(UsuarioHub) and TextoPreenchido(ClientId);
      CertPronto := TemCert and TemSenhaCert and TextoPreenchido(IdToken) and TemCsc;

      Result := TJSONObject.Create;
      try
        Result.AddPair('codigo', CodigoFilial);
        Result.AddPair('nome', Nome);
        Result.AddPair('somenteLeitura', TJSONBool.Create(True));
        Result.AddPair('consultaSimples', TJSONBool.Create(ParamFalhou));
        Result.AddPair('hubPronto', TJSONBool.Create(HubPronto));
        Result.AddPair('certificadoPronto', TJSONBool.Create(CertPronto));
        Result.AddPair('aviso',
          'Consulta da rotina 535. A alteração continua no WinThor. Senha, CSC, client secret e o arquivo do certificado A1 não são exibidos.');

        Pendencias := TJSONArray.Create;
        Result.AddPair('pendencias', Pendencias);
        if not FlagSim(UtilizaHub) then
          Pendencias.Add('Utiliza Payment Hub está desligado nesta filial.');
        if not TextoPreenchido(BaseUrl) then
          Pendencias.Add('HUBBASEURL não está preenchido na PARAMFILIAL.');
        if not TextoPreenchido(UsuarioHub) then
          Pendencias.Add('Usuário do Hub não está preenchido.');
        if not TemSenhaHub then
          Pendencias.Add('Senha do Hub não está preenchida.');
        if not TextoPreenchido(ClientId) then
          Pendencias.Add('HUBCLIENTID não está preenchido na PARAMFILIAL.');
        if not TemClientSecret then
          Pendencias.Add('HUBCLIENTSECRET não está preenchido na PARAMFILIAL.');
        if not TemCert then
          Pendencias.Add('Certificado A1 não informado na rotina 535.');
        if not TemSenhaCert then
          Pendencias.Add('Senha do certificado A1 não informada na rotina 535.');
        if not TextoPreenchido(IdToken) then
          Pendencias.Add('Id do token CSC não informado na rotina 535.');
        if not TemCsc then
          Pendencias.Add('Token CSC não informado na rotina 535.');
        if ParamFalhou then
          Pendencias.Add('Algum parâmetro da PARAMFILIAL não respondeu.');

        Grupos := TJSONArray.Create;
        Result.AddPair('grupos', Grupos);

        Emitente := NovoGrupo535('emitente', 'Emitente');
        Grupos.AddElement(Emitente);
        AddCampo535(CamposDoGrupo535(Emitente), 'CODIGO', 'Filial', CodigoFilial);
        AddCampo535(CamposDoGrupo535(Emitente), 'NOME', 'Nome', Nome);
        AddCampo535(CamposDoGrupo535(Emitente), 'RAZAOSOCIAL', 'Razão social', Razao);
        AddCampo535(CamposDoGrupo535(Emitente), 'FANTASIA', 'Fantasia', Fantasia);
        AddCampo535(CamposDoGrupo535(Emitente), 'CGC', 'CNPJ', Cgc);
        AddCampo535(CamposDoGrupo535(Emitente), 'IE', 'Inscrição estadual', Ie);
        AddCampo535(CamposDoGrupo535(Emitente), 'ENDERECO', 'Endereço', Endereco);
        AddCampo535(CamposDoGrupo535(Emitente), 'BAIRRO', 'Bairro', Bairro);
        AddCampo535(CamposDoGrupo535(Emitente), 'CIDADE', 'Cidade', Cidade);
        AddCampo535(CamposDoGrupo535(Emitente), 'UF', 'UF', Uf);
        AddCampo535(CamposDoGrupo535(Emitente), 'CEP', 'CEP', Cep);
        AddCampo535(CamposDoGrupo535(Emitente), 'TELEFONE', 'Telefone', Telefone);
        AddCampo535(CamposDoGrupo535(Emitente), 'CODMUN', 'Código do município', CodMun);
        AddCampo535(CamposDoGrupo535(Emitente), 'REGIME', 'Regime (CRT)', Regime);

        Certificado := NovoGrupo535('nfce', 'Certificado e CSC');
        Grupos.AddElement(Certificado);
        AddCampo535(CamposDoGrupo535(Certificado), 'AMBIENTE', 'Ambiente NFC-e', Ambiente);
        AddCampo535(CamposDoGrupo535(Certificado), 'TIPOIMPNFCE', 'Tipo de impressão NFC-e', TipoImp);
        AddSegredo535(CamposDoGrupo535(Certificado), 'CERTIFICADOA1', 'Certificado A1', TemCert);
        AddSegredo535(CamposDoGrupo535(Certificado), 'SENHACERTIFICADO', 'Senha do certificado', TemSenhaCert);
        AddCampo535(CamposDoGrupo535(Certificado), 'IDTOKENCERTIFICADOA1', 'Id do token CSC', IdToken);
        AddSegredo535(CamposDoGrupo535(Certificado), 'TOKENCERTIFICADOA1', 'Token CSC', TemCsc);
        AddCampo535(CamposDoGrupo535(Certificado), 'VERSAOLAYOUTNFCE', 'Versão do layout', VersaoLayout);
        AddCampo535(CamposDoGrupo535(Certificado), 'VERSAOQRCODE', 'Versão do QR Code', VersaoQr);

        Hub := NovoGrupo535('hub', 'Payment Hub');
        Grupos.AddElement(Hub);
        AddCampo535(CamposDoGrupo535(Hub), 'UTILIZAPAYMENTHUB', 'Utiliza Payment Hub', UtilizaHub);
        AddCampo535(CamposDoGrupo535(Hub), 'HUBBASEURL', 'URL base do Hub', BaseUrl);
        AddCampo535(CamposDoGrupo535(Hub), 'HUBUSERNAME', 'Usuário do Hub', UsuarioHub);
        AddSegredo535(CamposDoGrupo535(Hub), 'HUBPASSWORD', 'Senha do Hub', TemSenhaHub);
        AddCampo535(CamposDoGrupo535(Hub), 'HUBCLIENTID', 'Client ID', ClientId);
        AddSegredo535(CamposDoGrupo535(Hub), 'HUBCLIENTSECRET', 'Client secret', TemClientSecret);
        if UrlHub <> '' then
          AddCampo535(CamposDoGrupo535(Hub), 'HUBTOKEN', 'URL do token', UrlHub)
        else
          AddSegredo535(CamposDoGrupo535(Hub), 'HUBTOKEN', 'Token do Hub', TemTokenHub);
        AddCampo535(CamposDoGrupo535(Hub), 'HUBAPI', 'API do Hub', HubApi);
        AddCampo535(CamposDoGrupo535(Hub), 'VINCULAPAGTONFE', 'Vincula pagamento na NFC-e', Vincula);
      except
        Result.Free;
        raise;
      end;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function FilialExisteWinThor(AConfigPDV: TPDVConfig; const ACodFilial: string): Boolean;
var
  C: TConexoes;
  Q: TFDQuery;
begin
  Result := False;
  if Trim(ACodFilial) = '' then
    Exit;
  C := TConexoes.Create(AConfigPDV);
  try
    try
      C.ConectarWinThor;
    except
      on E: Exception do
        raise Exception.Create('WinThor indisponivel: ' + E.Message);
    end;
    Q := C.NovaQueryWinThor;
    try
      Q.SQL.Text := 'SELECT CODIGO FROM PCFILIAL WHERE CODIGO = :C';
      Q.ParamByName('C').AsString := Trim(ACodFilial);
      Q.Open;
      Result := not Q.IsEmpty;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

function FilialPermitidaSetup(AConfigPDV: TPDVConfig; AConfigApi: TApiConfig;
  const ACodFilial: string): Boolean;
var
  Cx: TCaixaPOS;
begin
  Result := FilialExisteWinThor(AConfigPDV, ACodFilial);
  if Result then
    Exit;
  for Cx in AConfigApi.ListarCaixas do
    if SameText(Cx.CodFilial, Trim(ACodFilial)) then
      Exit(True);
end;

end.
