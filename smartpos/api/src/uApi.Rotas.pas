unit uApi.Rotas;

(* Rotas REST do PDV 2030 para o smart POS (Horse).

  Toda rota, menos /status e /sessao/login, exige o cabeçalho  Authorization: Bearer <token>
  devolvido pelo login. A regra de negócio é a do PDV Windows (src/): estas rotas só chamam os
  repositórios e serviços que já existem, na mesma ordem das telas do 2030, sem alterar nada lá.

  Erros: 401 token inválido, 403 terminal não cadastrado, 409 a venda não está no estado certo,
  422 regra de negócio (EPDVErro, mesma mensagem do 2030), 500 erro inesperado.
  Corpo de erro: {"erro": "mensagem"} *)

interface

procedure RegistrarRotas;
{ Descarta sessões paradas há mais de HORAS_SESSAO_OCIOSA. O programa chama de tempos em tempos. }
procedure ExpirarSessoes;
{ Reenvia ao WinThor as notas do dia que ficaram off-line, um terminal livre de cada vez. }
procedure ReenviarNotasPendentes;
{ Porta do [Servidor] do PDV2030Api.ini. }
function PortaServidor: Integer;

implementation

uses
  Winapi.ActiveX, System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Math,
  Horse,
  uPDV.Tipos, uPDV.Venda, uPDV.Conexoes,
  uPDV.Repo.Cadastros, uPDV.Repo.Produtos, uPDV.Repo.Caixa, uPDV.Repo.Operador, uPDV.Repo.PedidoVA,
  uPDV.Servico.Login, uPDV.Servico.VendaBalcao, uPDV.Servico.VendaAssistida, uPDV.Servico.PaymentHub,
  uPDV.Repo.Importacao, uPDV.Repo.Exportacao, uPDV.Repo.VendaLocal, FireDAC.Comp.Client, FireDAC.Stan.Param,
  uApi.Config, uApi.Sessoes, uApi.Danfe, uApi.Espelho, uApi.Contingencia;

var
  Config: TApiConfig;
  Sessoes: TGerenciadorSessoes;

type
  EErroApi = class(Exception)
  public
    Status: Integer;
    constructor Create(AStatus: Integer; const AMensagem: string);
  end;

  TAcaoSessao = reference to function(S: TSessaoTerminal; Req: THorseRequest): TJSONValue;

constructor EErroApi.Create(AStatus: Integer; const AMensagem: string);
begin
  inherited Create(AMensagem);
  Status := AStatus;
end;

{ ---------- JSON ---------- }

function Corpo(Req: THorseRequest): TJSONObject;
var
  V: TJSONValue;
begin
  Result := nil;
  if Trim(Req.Body) <> '' then
  begin
    V := TJSONObject.ParseJSONValue(Req.Body);
    if V is TJSONObject then
      Result := TJSONObject(V)
    else
      V.Free;
  end;
  if Result = nil then
    Result := TJSONObject.Create;
end;

function LerStr(O: TJSONObject; const ANome: string; const APadrao: string = ''): string;
var
  V: TJSONValue;
begin
  V := O.GetValue(ANome);
  if (V = nil) or (V is TJSONNull) then
    Result := APadrao
  else
    Result := V.Value;
end;

function LerNum(O: TJSONObject; const ANome: string; APadrao: Double = 0): Double;
var
  V: TJSONValue;
begin
  V := O.GetValue(ANome);
  if V is TJSONNumber then
    Result := TJSONNumber(V).AsDouble
  else if (V <> nil) and not (V is TJSONNull) then
    Result := StrToFloatDef(V.Value.Replace(',', '.'), APadrao, TFormatSettings.Invariant)
  else
    Result := APadrao;
end;

function Num(AValor: Double): TJSONNumber;
begin
  Result := TJSONNumber.Create(AValor);
end;

function Erro(const AMensagem: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('erro', AMensagem);
end;

procedure Responder(Res: THorseResponse; AStatus: Integer; AConteudo: TJSONValue);
begin
  Res.ContentType('application/json; charset=utf-8');
  Res.Send(AConteudo.ToJSON).Status(AStatus);
  AConteudo.Free;
end;

{ ---------- sessão ---------- }

function TokenDaRequisicao(Req: THorseRequest): string;
begin
  Result := Trim(Req.Headers['Authorization']);
  if SameText(Copy(Result, 1, 7), 'Bearer ') then
    Result := Trim(Copy(Result, 8, MaxInt));
end;

procedure Executar(Req: THorseRequest; Res: THorseResponse; AAcao: TAcaoSessao);
var
  S: TSessaoTerminal;
  R: TJSONValue;
begin
  S := Sessoes.BuscarETravar(TokenDaRequisicao(Req));
  if S = nil then
  begin
    Responder(Res, 401, Erro('Sessão inválida ou expirada. Faça o login de novo.'));
    Exit;
  end;
  { ACBr (assinatura do XML da NFC-e) usa COM; cada requisição do Horse roda numa thread própria. }
  CoInitialize(nil);
  try
    try
      R := AAcao(S, Req);
      if R = nil then
        R := TJSONObject.Create;
      Responder(Res, 200, R);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: EPDVErro do
        Responder(Res, 422, Erro(E.Message));
      on E: Exception do
        Responder(Res, 500, Erro(E.ClassName + ': ' + E.Message));
    end;
  finally
    CoUninitialize;
    S.Liberar;
  end;
end;

{ Senha de supervisor (frm00900 / TFrmAutorizacao do PDV Windows): matrícula + senha no corpo. }
function Autorizar(S: TSessaoTerminal; O: TJSONObject; const AMotivo: string): Integer;
var
  Login: TServicoLogin;
  Sup: TJSONObject;
begin
  Result := 0;
  Sup := O.GetValue('supervisor') as TJSONObject;
  if Sup <> nil then
    Result := Trunc(LerNum(Sup, 'matricula'));
  if Result <= 0 then
    raise EErroApi.Create(403, AMotivo + ': precisa da senha do supervisor.');
  Login := TServicoLogin.Create(S.Config, S.Conexoes);
  try
    if not Login.ConfereSenha(Result, LerStr(Sup, 'senha')) then
      raise EErroApi.Create(403, 'Usuário/Senha não Autorizado');
  finally
    Login.Free;
  end;
end;

procedure ExigirVendaAberta(S: TSessaoTerminal);
begin
  if not S.VendaAberta then
    raise EErroApi.Create(409, 'Não há venda em andamento. Abra uma venda primeiro.');
end;

{ ---------- conversões ---------- }

function VendaJson(S: TSessaoTerminal): TJSONObject;
var
  Itens, Pags: TJSONArray;
  It: TItemVenda;
  Pg: TPagamentoVenda;
  O: TJSONObject;
  I: Integer;
  Troco: Currency;
begin
  Result := TJSONObject.Create;
  Result.AddPair('aberta', TJSONBool.Create(S.VendaAberta));
  Itens := TJSONArray.Create;
  for I := 0 to High(S.Venda.Itens) do
  begin
    It := S.Venda.Itens[I];
    O := TJSONObject.Create;
    O.AddPair('seq', Num(I + 1));
    O.AddPair('codprod', Num(It.Produto.CodProd));
    O.AddPair('codbarra', It.Produto.CodBarra);
    O.AddPair('descricao', It.Produto.Descricao);
    O.AddPair('unidade', It.Produto.Unidade);
    O.AddPair('qtde', Num(It.Qtde));
    O.AddPair('preco', Num(It.Produto.PVenda));
    O.AddPair('total', Num(It.Total));
    O.AddPair('emOferta', TJSONBool.Create(It.Produto.EmOferta));
    Itens.AddElement(O);
  end;
  Result.AddPair('itens', Itens);
  Pags := TJSONArray.Create;
  Troco := 0;
  for Pg in S.Venda.Pagamentos do
  begin
    O := TJSONObject.Create;
    O.AddPair('codcob', Pg.CodCob);
    O.AddPair('descricao', Pg.Descricao);
    O.AddPair('valor', Num(Pg.Valor));
    O.AddPair('valorEntregue', Num(Pg.ValorEntregue));
    O.AddPair('troco', Num(Pg.Troco));
    Pags.AddElement(O);
    Troco := Troco + Pg.Troco;
  end;
  Result.AddPair('pagamentos', Pags);
  Result.AddPair('subtotal', Num(S.Venda.SubtotalItens));
  Result.AddPair('desconto', Num(S.Venda.VlDesconto));
  Result.AddPair('total', Num(S.Venda.Total));
  Result.AddPair('pago', Num(S.Venda.TotalPago));
  Result.AddPair('falta', Num(Max(0, S.Venda.Total - S.Venda.TotalPago)));
  Result.AddPair('troco', Num(Troco));
  if S.Venda.Consumidor.Informado then
    Result.AddPair('cpf', S.Venda.Consumidor.CgcEnt)
  else
    Result.AddPair('cpf', TJSONNull.Create);
end;

{ ---------- /status e /sessao ---------- }

procedure RotaStatus(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.AddPair('servico', 'PDV2030 API smart POS');
  O.AddPair('horario', DateToISO8601(Now, False));
  Responder(Res, 200, O);
end;

procedure RotaLogin(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  B, O: TJSONObject;
  Serial, Banco, Outro: string;
  S: TSessaoTerminal;
  Login: TServicoLogin;
  Token: string;
begin
  B := Corpo(Req);
  S := nil;
  try
    try
      Serial := LerStr(B, 'serial');
      if not Config.BancoDoTerminal(Serial, Banco) then
        raise EErroApi.Create(403, Format('Terminal %s não cadastrado no servidor ([Terminais] do PDV2030Api.ini).', [Serial]));
      S := TSessaoTerminal.Create(Serial, Config.ConfigPDV, Banco);
      Login := TServicoLogin.Create(S.Config, S.Conexoes);
      try
        S.Contexto := Login.Autenticar(Trunc(LerNum(B, 'matricula')), LerStr(B, 'senha'));
      finally
        Login.Free;
      end;
      { Um POS = um caixa: o mesmo NUMCX em dois terminais duplicaria cupom e série. }
      Outro := Sessoes.TerminalNoCaixa(S.Contexto.Parametros.NumCx, Serial);
      if Outro <> '' then
        raise EErroApi.Create(409, Format('O caixa %d já está aberto no terminal %s. Feche a sessão lá ou ajuste o [Terminais] do PDV2030Api.ini.',
          [S.Contexto.Parametros.NumCx, Outro]));
      Token := Sessoes.Adicionar(S);
      S := nil; // agora é do gerenciador

      O := TJSONObject.Create;
      O.AddPair('token', Token);
      Responder(Res, 200, O);
    except
      on E: EErroApi do
        Responder(Res, E.Status, Erro(E.Message));
      on E: EPDVErro do
        Responder(Res, 422, Erro(E.Message));
      on E: Exception do
        Responder(Res, 500, Erro(E.ClassName + ': ' + E.Message));
    end;
  finally
    S.Free;
    B.Free;
  end;
end;

procedure RotaSessao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      O, Op, Cx: TJSONObject;
      P: TParametrosPDV;
    begin
      P := S.Contexto.Parametros;
      O := TJSONObject.Create;
      Op := TJSONObject.Create;
      Op.AddPair('matricula', Num(S.Contexto.Operador.CodFunc));
      Op.AddPair('nome', S.Contexto.Operador.Nome);
      O.AddPair('operador', Op);
      Cx := TJSONObject.Create;
      Cx.AddPair('numcx', Num(P.NumCx));
      Cx.AddPair('filial', P.CodFilial);
      Cx.AddPair('serie', P.Serie);
      Cx.AddPair('empresa', P.Empresa);
      Cx.AddPair('pixHabilitado', TJSONBool.Create(TServicoPaymentHub.HubPronto(P)));
      Cx.AddPair('nfceCertificado535', TJSONBool.Create(P.Certificado535Pronto));
      O.AddPair('caixa', Cx);
      O.AddPair('winthorOnline', TJSONBool.Create(S.Conexoes.WinThorDisponivel));
      O.AddPair('vendaAberta', TJSONBool.Create(S.VendaAberta));
      Result := O;
    end);
end;

procedure RotaLogout(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Caixa: TRepoCaixa;
    begin
      if S.VendaAberta and (Length(S.Venda.Itens) > 0) then
        raise EErroApi.Create(409, 'Existe uma venda iniciada. Finalize ou cancele a venda antes de sair.');
      Caixa := TRepoCaixa.Create(S.Conexoes);
      try
        Caixa.FecharSessao(S.Contexto);
      finally
        Caixa.Free;
      end;
      Sessoes.Remover(S.Token);
      Result := nil;
    end);
end;

{ ---------- caixa ---------- }

procedure RotaInicioDia(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Caixa: TRepoCaixa;
      Ini: TResultadoInicioDia;
      O: TJSONObject;
    begin
      Caixa := TRepoCaixa.Create(S.Conexoes);
      try
        Ini := Caixa.RegistrarInicioDia(S.Contexto);
      finally
        Caixa.Free;
      end;
      O := TJSONObject.Create;
      O.AddPair('jaEstavaAberto', TJSONBool.Create(not Ini.GravouLocal));
      O.AddPair('winthorAtualizado', TJSONBool.Create(Ini.WinThorAtualizado));
      O.AddPair('mensagem', Ini.MensagemWinThor);
      Result := O;
    end);
end;

function MovimentoCaixa(S: TSessaoTerminal; R: THorseRequest; const ATipo, ANome: string): TJSONValue;
var
  B, O: TJSONObject;
  Caixa: TRepoCaixa;
  Par: TParametrosSangria;
  Valor, Disponivel: Currency;
  Banco: Integer;
  Mov: TMovimentoCaixa;
begin
  B := Corpo(R);
  Caixa := TRepoCaixa.Create(S.Conexoes);
  try
    Valor := LerNum(B, 'valor');
    if Valor <= 0 then
      raise EErroApi.Create(422, 'Informe o valor.');
    Par := Caixa.ParametrosSangria;
    if Par.SenhaSangSupr then
      Autorizar(S, B, ANome);
    Banco := Trunc(LerNum(B, 'codbanco', Par.CodBanco));
    if Banco <= 0 then
      raise EErroApi.Create(422, 'Nenhum banco foi selecionado. Verifique a importação ou o banco selecionado nos parametros.');
    if ATipo = 'A' then
    begin
      Disponivel := Par.ValorMaiorSangria + Caixa.ValorDinheiroCaixa(S.Contexto.Operador.CodFunc, Par.IncluirSuprimento);
      if Valor > Disponivel then
        raise EErroApi.Create(422, 'Não foi possível efetuar a Sangria.'#13'Valor da Sangria maior que o valor em caixa.');
    end;
    Mov := Caixa.RegistrarMovimento(S.Contexto, ATipo, Banco, Valor);
    O := TJSONObject.Create;
    O.AddPair('coo', Num(Mov.COO));
    O.AddPair('valor', Num(Mov.Valor));
    O.AddPair('impressao', TDanfeBuilder.Comprovante(S.Contexto, UpperCase(ANome),
      [Format('Valor R$ %s', [FormatFloat('#,##0.00', Mov.Valor)]),
       Format('Banco %d', [Mov.CodBanco]), Format('COO %d', [Mov.COO]), LerStr(B, 'observacao')]));
    Result := O;
  finally
    Caixa.Free;
    B.Free;
  end;
end;

procedure RotaSangria(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      Result := MovimentoCaixa(S, R, 'A', 'Sangria');
    end);
end;

procedure RotaSuprimento(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      Result := MovimentoCaixa(S, R, 'U', 'Suprimento');
    end);
end;

{ W - Valida Notas no WinThor: envia as notas do dia que ficaram só no caixa. }
procedure RotaValidarNotas(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Serv: TServicoVendaBalcao;
      Resumo: TResumoValidaNotas;
      O: TJSONObject;
    begin
      if not S.Conexoes.WinThorDisponivel then
        try
          S.Conexoes.ConectarWinThor;
        except
          raise EErroApi.Create(422, 'O sistema está trabalhando off-line. Tente enviar as notas mais tarde.');
        end;
      Serv := TServicoVendaBalcao.Create(S.Config, S.Conexoes);
      try
        Resumo := Serv.ValidarNotas(S.Contexto, Date, Date);
      finally
        Serv.Free;
      end;
      O := TJSONObject.Create;
      O.AddPair('verificadas', Num(Resumo.Verificadas));
      O.AddPair('enviadas', Num(Resumo.Enviadas));
      O.AddPair('jaExistiam', Num(Resumo.JaExistiam));
      O.AddPair('erros', Num(Resumo.Erros));
      O.AddPair('mensagens', Resumo.Mensagens);
      Result := O;
    end);
end;

{ ---------- cadastros ---------- }

procedure RotaProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Cad: TRepoCadastros;
      P: TProdutoVenda;
      Cod: string;
      O: TJSONObject;
      Regiao: Integer;
    begin
      Cod := R.Params['codigo'];
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        Regiao := S.Venda.NumRegiao;
        if Regiao <= 0 then
          Regiao := Cad.RegiaoPadrao;
        if not Cad.BuscarProduto(Cod, S.Contexto.Parametros.CodFilial, Regiao, P) then
          raise EErroApi.Create(404, Format('Produto %s não encontrado. %s',
            [Cod, Cad.MotivoProdutoNaoEncontrado(Cod, S.Contexto.Parametros.CodFilial, Regiao)]));
      finally
        Cad.Free;
      end;
      O := TJSONObject.Create;
      O.AddPair('codprod', Num(P.CodProd));
      O.AddPair('descricao', P.Descricao);
      O.AddPair('unidade', P.Unidade);
      O.AddPair('embalagem', P.Embalagem);
      O.AddPair('preco', Num(P.PVenda));
      O.AddPair('emOferta', TJSONBool.Create(P.EmOferta));
      O.AddPair('aceitaFracao', TJSONBool.Create(P.AceitaFracao));
      Result := O;
    end);
end;

{ P - Localizar produto (frm00102). }
procedure RotaBuscarProdutos(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Prod: TRepoProdutos;
      Cad: TRepoCadastros;
      Par: TParametrosPesquisa;
      F: TFiltroLocalizarProduto;
      Lista: TProdutosPesquisa;
      P: TProdutoPesquisa;
      A: TJSONArray;
      O: TJSONObject;
    begin
      Prod := TRepoProdutos.Create(S.Conexoes);
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        Par := Prod.ParametrosPesquisa;
        if Par.PesquisaProduto = 'N' then
          raise EErroApi.Create(422, 'Pesquisa de produto não permitida neste caixa.');
        F := Default(TFiltroLocalizarProduto);
        F.CodFilial := S.Contexto.Parametros.CodFilial;
        F.UsaTributacaoPorUF := Par.UsaTributacaoPorUF;
        F.UFDestino := S.Contexto.Parametros.Estado;
        F.NumRegiao := Par.NumRegiaoTributacao;
        if F.NumRegiao <= 0 then
          F.NumRegiao := Cad.RegiaoPadrao;
        F.Descricao := R.Query['busca'];
        Lista := Prod.Localizar(F);
      finally
        Cad.Free;
        Prod.Free;
      end;
      A := TJSONArray.Create;
      for P in Lista do
      begin
        O := TJSONObject.Create;
        O.AddPair('codprod', Num(P.CodProd));
        O.AddPair('codbarra', FormatFloat('0', P.CodBarra));
        O.AddPair('descricao', P.Descricao);
        O.AddPair('unidade', P.Unidade);
        O.AddPair('preco', Num(P.PVenda));
        O.AddPair('marca', P.Marca);
        A.AddElement(O);
      end;
      Result := A;
    end);
end;

{ ---------- venda de balcão ---------- }

procedure RotaNovaVenda(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Cad: TRepoCadastros;
      Cli: TClienteVenda;
      Vend: Integer;
    begin
      if S.VendaAberta and (Length(S.Venda.Itens) > 0) then
        raise EErroApi.Create(409, 'Já existe uma venda em andamento neste caixa.');
      S.NovaVenda;
      { Mesmos padrões do NovaVenda/MontarVenda do PDV Windows: consumidor final + vendedor do caixa. }
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        S.Venda.NumRegiao := Cad.RegiaoPadrao;
        S.Venda.CodCli := S.Contexto.Parametros.ConsumidorFinal;
        if Cad.BuscarCliente(S.Venda.CodCli, Cli) then
        begin
          S.Venda.CodPlPag := Cli.CodPlPag;
          S.Venda.CodCob := Cli.CodCob;
          if Cli.NumRegiao > 0 then
            S.Venda.NumRegiao := Cli.NumRegiao;
        end;
        if S.Venda.CodCob = '' then
          S.Venda.CodCob := 'D';
        Vend := S.Contexto.Parametros.CodVendedor;
        if Vend <= 0 then
          Vend := S.Contexto.Operador.CodVend;
        S.Venda.CodVend := Vend;
        S.Venda.CodSup := Cad.SupervisorDoVendedor(Vend);
      finally
        Cad.Free;
      end;
      Result := VendaJson(S);
    end);
end;

procedure RotaVendaAtual(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      Result := VendaJson(S);
    end);
end;

procedure RotaAdicionarItem(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      Cad: TRepoCadastros;
      Item: TItemVenda;
      Cod: string;
      Qt: Double;
    begin
      ExigirVendaAberta(S);
      if Length(S.Venda.Pagamentos) > 0 then
        raise EErroApi.Create(409, 'A venda já tem pagamento. Não é possível incluir itens.');
      B := Corpo(R);
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        Cod := LerStr(B, 'codigo');
        Qt := LerNum(B, 'qtde', 1);
        if Qt <= 0 then
          raise EErroApi.Create(422, 'Quantidade inválida.');
        Item := Default(TItemVenda);
        if not Cad.BuscarProduto(Cod, S.Contexto.Parametros.CodFilial, S.Venda.NumRegiao, Item.Produto) then
          raise EErroApi.Create(404, Format('Produto %s não encontrado. %s',
            [Cod, Cad.MotivoProdutoNaoEncontrado(Cod, S.Contexto.Parametros.CodFilial, S.Venda.NumRegiao)]));
        if Item.Produto.ProibidaVenda then
          raise EErroApi.Create(422, 'Venda proibida para este produto.');
        if (Frac(Qt) <> 0) and not Item.Produto.AceitaFracao then
          raise EErroApi.Create(422, 'Este produto não aceita venda fracionada.');
        Item.Qtde := Qt;
        Item.Total := ArredondaValor(Item.Produto.PVenda * Qt);
        if Length(S.Venda.Itens) = 0 then
          S.Venda.HoraInicio := Now; // NFSAID.HORAINICIO: hora do primeiro item
        S.Venda.Itens := S.Venda.Itens + [Item];
      finally
        Cad.Free;
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

{ Muda a quantidade de um item (o POS usa + e −). Diminuir conta como cancelamento parcial. }
procedure RotaAlterarItem(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      Idx: Integer;
      Qt: Double;
    begin
      ExigirVendaAberta(S);
      B := Corpo(R);
      try
        Idx := StrToIntDef(R.Params['seq'], 0) - 1;
        if (Idx < 0) or (Idx > High(S.Venda.Itens)) then
          raise EErroApi.Create(404, 'Item não encontrado.');
        Qt := LerNum(B, 'qtde');
        if Qt <= 0 then
          raise EErroApi.Create(422, 'Quantidade inválida. Para tirar o item use o cancelamento.');
        if (Frac(Qt) <> 0) and not S.Venda.Itens[Idx].Produto.AceitaFracao then
          raise EErroApi.Create(422, 'Este produto não aceita venda fracionada.');
        if (Qt < S.Venda.Itens[Idx].Qtde) and (S.Contexto.Parametros.CancelarItem <> 'S') then
          Autorizar(S, B, 'Cancelar item');
        S.Venda.Itens[Idx].Qtde := Qt;
        S.Venda.Itens[Idx].Total := ArredondaValor(S.Venda.Itens[Idx].Produto.PVenda * Qt);
      finally
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

procedure RotaCancelarItem(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      Idx: Integer;
      Itens: TItensVenda;
    begin
      ExigirVendaAberta(S);
      if Length(S.Venda.Pagamentos) > 0 then
        raise EErroApi.Create(409, 'A venda já tem pagamento. Não é possível cancelar itens.');
      B := Corpo(R);
      try
        Idx := StrToIntDef(R.Params['seq'], 0) - 1;
        if (Idx < 0) or (Idx > High(S.Venda.Itens)) then
          raise EErroApi.Create(404, 'Item não encontrado.');
        if S.Contexto.Parametros.CancelarItem <> 'S' then
          Autorizar(S, B, 'Cancelar item');
        Itens := S.Venda.Itens;
        Delete(Itens, Idx, 1);
        S.Venda.Itens := Itens;
      finally
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

procedure RotaCancelarVenda(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      Pg: TPagamentoVenda;
    begin
      ExigirVendaAberta(S);
      for Pg in S.Venda.Pagamentos do
        if (Pg.CodCob <> Config.CodCobDaForma('dinheiro')) then
          raise EErroApi.Create(409, 'A venda tem pagamento eletrônico. Estorne o pagamento antes de cancelar.');
      B := Corpo(R);
      try
        if (Length(S.Venda.Itens) > 0) and (S.Contexto.Parametros.CancelarVenda <> 'S') then
          Autorizar(S, B, 'Cancelar venda');
      finally
        B.Free;
      end;
      S.VendaAberta := False;
      S.Venda := Default(TVendaBalcao);
      Result := VendaJson(S);
    end);
end;

procedure RotaConsumidor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      Doc: string;
    begin
      ExigirVendaAberta(S);
      B := Corpo(R);
      try
        Doc := LerStr(B, 'cpf');
        S.Venda.Consumidor := Default(TConsumidorBalcao);
        if Trim(Doc) <> '' then
        begin
          S.Venda.Consumidor.Informado := True;
          S.Venda.Consumidor.CgcEnt := Trim(Doc);
          S.Venda.Consumidor.Cliente := LerStr(B, 'nome', 'CONSUMIDOR FINAL');
        end;
      finally
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

{ D - Desconto no fechamento (frm00300), com senha de supervisor como no 2030. }
procedure RotaDesconto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B: TJSONObject;
      V: Currency;
    begin
      ExigirVendaAberta(S);
      if Length(S.Venda.Pagamentos) > 0 then
        raise EErroApi.Create(409, 'A venda já tem pagamento. Não é possível dar desconto.');
      B := Corpo(R);
      try
        V := ArredondaValor(LerNum(B, 'valor'));
        if (V < 0) or (V >= S.Venda.SubtotalItens) then
          raise EErroApi.Create(422, 'Desconto Inválido');
        if V > 0 then
          S.Venda.CodFuncLibDesc := Autorizar(S, B, 'Desconto')
        else
          S.Venda.CodFuncLibDesc := 0;
        S.Venda.VlDesconto := V;
        if S.Venda.SubtotalItens > 0 then
          S.Venda.PerDesc := V / S.Venda.SubtotalItens * 100;
      finally
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

{ Pagamento já feito no POS (dinheiro, ou cartão aprovado no app da Getnet). }
procedure RotaPagamento(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B, Tef: TJSONObject;
      Cad: TRepoCadastros;
      Cob: TCobranca;
      Pg: TPagamentoVenda;
      Forma, CodCob: string;
      Valor, Falta: Currency;
    begin
      ExigirVendaAberta(S);
      if Length(S.Venda.Itens) = 0 then
        raise EErroApi.Create(409, 'A venda não tem itens.');
      B := Corpo(R);
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        Forma := LowerCase(LerStr(B, 'forma'));
        CodCob := LerStr(B, 'codcob', Config.CodCobDaForma(Forma));
        if CodCob = '' then
          raise EErroApi.Create(422, 'Forma de pagamento não configurada: ' + Forma);
        if Forma = 'pix' then
          raise EErroApi.Create(422, 'O PIX é feito pela rota /vendas/atual/pix.');
        if not Cad.BuscarCobranca(CodCob, Cob) then
          raise EErroApi.Create(422, 'Cobrança não encontrada no caixa: ' + CodCob);
        Falta := S.Venda.Total - S.Venda.TotalPago;
        if Falta <= 0 then
          raise EErroApi.Create(409, 'A venda já está paga.');
        Valor := ArredondaValor(LerNum(B, 'valor', Falta));
        if Valor <= 0 then
          raise EErroApi.Create(422, 'Informe o valor.');
        { Mesma regra do frm00300: só dinheiro pode passar do que falta (vira troco). }
        if (Valor > Falta) and (CodCob <> Config.CodCobDaForma('dinheiro')) then
          raise EErroApi.Create(422, 'O valor não pode ser maior que o saldo da venda.');

        Pg := Default(TPagamentoVenda);
        Pg.CodCob := Cob.CodCob;
        Pg.Descricao := Cob.Descricao;
        Pg.CodCobSefaz := Cob.CodCobSefaz;
        Pg.ValorEntregue := Valor;
        if Valor > Falta then
        begin
          Pg.Valor := Falta;
          Pg.Troco := Valor - Falta;
        end
        else
          Pg.Valor := Valor;
        { Dados do cartão aprovados no app da Getnet (NSU, autorização, bandeira). O PDV Windows
          ainda não grava TEF (SiTef pendente); por enquanto ficam no registro do servidor. }
        Tef := B.GetValue('tef') as TJSONObject;
        if Tef <> nil then
          Writeln(Format('[TEF] caixa %d forma %s valor %s nsu %s aut %s bandeira %s',
            [S.Contexto.Parametros.NumCx, Forma, FormatFloat('0.00', Pg.Valor), LerStr(Tef, 'nsu'),
             LerStr(Tef, 'autorizacao'), LerStr(Tef, 'bandeira')]));
        S.Venda.Pagamentos := S.Venda.Pagamentos + [Pg];
      finally
        Cad.Free;
        B.Free;
      end;
      Result := VendaJson(S);
    end);
end;

{ PIX pelo Payment Hub (rotina 535): gera o QR. O POS mostra e consulta o status. }
procedure RotaCriarPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Cad: TRepoCadastros;
      Cob: TCobranca;
      Hub: TServicoPaymentHub;
      Falta: Currency;
      O: TJSONObject;
    begin
      ExigirVendaAberta(S);
      if not TServicoPaymentHub.HubPronto(S.Contexto.Parametros) then
        raise EErroApi.Create(422, TServicoPaymentHub.MensagemHubDesligado);
      Falta := S.Venda.Total - S.Venda.TotalPago;
      if Falta <= 0 then
        raise EErroApi.Create(409, 'A venda já está paga.');
      Cad := TRepoCadastros.Create(S.Conexoes);
      try
        if not Cad.BuscarCobranca(Config.CodCobDaForma('pix'), Cob) then
          raise EErroApi.Create(422, 'Cobrança PIX não encontrada no caixa: ' + Config.CodCobDaForma('pix'));
      finally
        Cad.Free;
      end;
      Hub := TServicoPaymentHub.Create;
      try
        S.Pix := Default(TPixPendente);
        S.Pix.Hub := Hub.CriarPagamento(S.Contexto.Parametros, Falta, Cob.NomeCarteiraDigital,
          S.Contexto.Parametros.CodFilial, S.Contexto.Parametros.NumCx);
      finally
        Hub.Free;
      end;
      if not S.Pix.Hub.Sucesso then
        raise EErroApi.Create(422, 'erro ao gerar qrcode: ' + S.Pix.Hub.Mensagem);
      S.Pix.Ativo := True;
      S.Pix.Valor := Falta;
      S.Pix.CodCob := Cob.CodCob;
      S.Pix.Descricao := Cob.Descricao;
      S.Pix.CodCobSefaz := Cob.CodCobSefaz;
      S.Pix.NomeCarteira := Cob.NomeCarteiraDigital;
      O := TJSONObject.Create;
      O.AddPair('valor', Num(Falta));
      O.AddPair('qrcodePngBase64', S.Pix.Hub.QrCodePngBase64);
      O.AddPair('transacao', S.Pix.Hub.ProcessorTransactionId);
      Result := O;
    end);
end;

procedure RotaStatusPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Hub: TServicoPaymentHub;
      St: TResultadoPagHub;
      Pg: TPagamentoVenda;
      O: TJSONObject;
      Txt: string;
    begin
      ExigirVendaAberta(S);
      if not S.Pix.Ativo then
        raise EErroApi.Create(409, 'Não há PIX aguardando pagamento.');
      Hub := TServicoPaymentHub.Create;
      try
        St := Hub.ConsultarStatus(S.Contexto.Parametros, S.Contexto.Parametros.CodFilial,
          S.Contexto.Parametros.NumCx, S.Pix.Hub.ProcessorTransactionId);
      finally
        Hub.Free;
      end;
      case St.Status of
        sphAprovado: Txt := 'aprovado';
        sphPendente: Txt := 'pendente';
        sphCancelado: Txt := 'cancelado';
        sphErro: Txt := 'erro';
      else
        Txt := 'desconhecido';
      end;
      if St.Status = sphAprovado then
      begin
        { Mesmo preenchimento do fechamento do PDV Windows (uPDV.UI.Fechamento, pagamento Hub). }
        Pg := Default(TPagamentoVenda);
        Pg.CodCob := S.Pix.CodCob;
        Pg.Descricao := S.Pix.Descricao;
        Pg.CodCobSefaz := S.Pix.CodCobSefaz;
        if Pg.CodCobSefaz = '' then
          Pg.CodCobSefaz := '17';
        Pg.Valor := S.Pix.Valor;
        Pg.ValorEntregue := S.Pix.Valor;
        Pg.CarteiraDigital := True;
        Pg.NsuPagDigital := St.Nsu;
        Pg.NumTransPagDigital := S.Pix.Hub.ProcessorTransactionId;
        if Pg.NumTransPagDigital = '' then
          Pg.NumTransPagDigital := S.Pix.Hub.TransactionId;
        Pg.ProcessadorTransPagDigital := St.Processador;
        Pg.NomeCarteiraDigital := S.Pix.NomeCarteira;
        S.Venda.Pagamentos := S.Venda.Pagamentos + [Pg];
        S.Pix.Ativo := False;
      end
      else if St.Status in [sphCancelado, sphErro] then
        S.Pix.Ativo := False;
      O := TJSONObject.Create;
      O.AddPair('status', Txt);
      O.AddPair('mensagem', St.Mensagem);
      O.AddPair('venda', VendaJson(S));
      Result := O;
    end);
end;

{ S - Fechamento: grava no Firebird, emite a NFC-e, envia ao WinThor (TServicoVendaBalcao.Finalizar). }
procedure RotaFinalizar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Serv: TServicoVendaBalcao;
      Fim: TResultadoVendaBalcao;
      O, N, Danfe: TJSONObject;
    begin
      ExigirVendaAberta(S);
      if Length(S.Venda.Itens) = 0 then
        raise EErroApi.Create(409, 'A venda não tem itens.');
      if S.Venda.TotalPago < S.Venda.Total then
        raise EErroApi.Create(409, 'Falta pagar ' + FormatFloat('#,##0.00', S.Venda.Total - S.Venda.TotalPago) + '.');
      if S.Pix.Ativo then
        raise EErroApi.Create(409, 'Há um PIX aguardando pagamento.');
      if not S.Conexoes.WinThorDisponivel then
        try
          S.Conexoes.ConectarWinThor;
        except
          { Segue off-line: a venda fica no caixa e vai pelo "Enviar notas". }
        end;
      Serv := TServicoVendaBalcao.Create(S.Config, S.Conexoes);
      try
        Fim := Serv.Finalizar(S.Contexto, S.Venda);
      finally
        Serv.Free;
      end;
      Danfe := nil;
      if Fim.NFCe.Autorizada or Fim.NFCe.Contingencia then
      begin
        Danfe := TDanfeBuilder.Montar(S.Contexto, S.Venda, Fim.NumNota, Fim.NFCe, Fim.Troco);
        S.UltimoDanfe := Danfe.ToJSON;
      end;
      S.VendaAberta := False;

      O := TJSONObject.Create;
      O.AddPair('numNota', Num(Fim.NumNota));
      O.AddPair('troco', Num(Fim.Troco));
      O.AddPair('enviadaWinThor', TJSONBool.Create(Fim.EnviadaWinThor));
      O.AddPair('numTransVenda', Num(Fim.NumTransVenda));
      O.AddPair('mensagem', Fim.MensagemEnvio);
      N := TJSONObject.Create;
      N.AddPair('tentouEmitir', TJSONBool.Create(Fim.NFCe.TentouEmitir));
      N.AddPair('autorizada', TJSONBool.Create(Fim.NFCe.Autorizada));
      N.AddPair('contingencia', TJSONBool.Create(Fim.NFCe.Contingencia));
      N.AddPair('chave', Fim.NFCe.Chave);
      N.AddPair('protocolo', Fim.NFCe.Protocolo);
      N.AddPair('mensagem', Fim.NFCe.Mensagem);
      O.AddPair('nfce', N);
      if Danfe <> nil then
        O.AddPair('impressao', Danfe)
      else
        O.AddPair('impressao', TJSONNull.Create);
      Result := O;
    end);
end;

procedure RotaSegundaVia(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      if S.UltimoDanfe = '' then
        raise EErroApi.Create(404, 'Nenhuma nota emitida nesta sessão.');
      Result := TJSONObject.ParseJSONValue(S.UltimoDanfe);
    end);
end;

{ ---------- venda assistida ---------- }

procedure RotaPedidosVA(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Serv: TServicoVendaAssistida;
      F: TFiltroPedidosVA;
      Lista: TPedidosVAResumo;
      P: TPedidoVAResumo;
      A: TJSONArray;
      O: TJSONObject;
    begin
      if not S.Conexoes.WinThorDisponivel then
        raise EErroApi.Create(422, 'A venda assistida precisa do WinThor on-line.');
      F := Default(TFiltroPedidosVA);
      F.NumPed := StrToInt64Def(R.Query['numped'], 0);
      F.CodCli := StrToInt64Def(R.Query['codcli'], 0);
      F.DataIni := Date - S.Config.DiasPedidosVA;
      F.DataFim := Date;
      Serv := TServicoVendaAssistida.Create(S.Conexoes);
      try
        Lista := Serv.ListarPendentes(S.Contexto, F);
      finally
        Serv.Free;
      end;
      A := TJSONArray.Create;
      for P in Lista do
      begin
        O := TJSONObject.Create;
        O.AddPair('numped', Num(P.NumPed));
        O.AddPair('data', DateToISO8601(P.Data, False));
        O.AddPair('codcli', Num(P.CodCli));
        O.AddPair('cliente', P.Cliente);
        O.AddPair('vendedor', P.Vendedor);
        O.AddPair('valor', Num(P.VlAtend));
        O.AddPair('codcob', P.CodCob);
        O.AddPair('cobranca', P.Cobranca);
        O.AddPair('plano', P.PlPag);
        A.AddElement(O);
      end;
      Result := A;
    end);
end;

procedure RotaItensVA(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Repo: TRepoPedidoVA;
      NumPed: Int64;
      It: TItemPedidoVA;
      Pr: TPrestPedidoVA;
      O, X: TJSONObject;
      A: TJSONArray;
    begin
      NumPed := StrToInt64Def(R.Params['numped'], 0);
      Repo := TRepoPedidoVA.Create(S.Conexoes);
      try
        O := TJSONObject.Create;
        A := TJSONArray.Create;
        O.AddPair('itens', A);
        for It in Repo.ItensPedido(NumPed) do
        begin
          X := TJSONObject.Create;
          X.AddPair('codprod', Num(It.CodProd));
          X.AddPair('descricao', It.Descricao);
          X.AddPair('qtde', Num(It.Qt));
          X.AddPair('preco', Num(It.PVenda));
          X.AddPair('tipoEntrega', It.TipoEntrega);
          A.AddElement(X);
        end;
        A := TJSONArray.Create;
        O.AddPair('formaPagamento', A);
        for Pr in Repo.FormaPagtoPedido(NumPed) do
        begin
          X := TJSONObject.Create;
          X.AddPair('cobranca', Pr.Cobranca);
          X.AddPair('parcelas', Num(Pr.QtParcelas));
          X.AddPair('valor', Num(Pr.Valor));
          A.AddElement(X);
        end;
        O.AddPair('temRetiradaImediata', TJSONBool.Create(Repo.TemItemRI(NumPed)));
        O.AddPair('temLote', TJSONBool.Create(Repo.TemProdutoComLote(NumPed)));
      finally
        Repo.Free;
      end;
      Result := O;
    end);
end;

{ F - Finalizar a venda assistida (P_FATURA_AUTOSERVICO_VA), como TFrmVendaAssistida.Finalizar. }
procedure RotaFaturarVA(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      Serv: TServicoVendaAssistida;
      RepoPed: TRepoPedidoVA;
      RepoOp: TRepoOperador;
      F: TFiltroPedidosVA;
      Lista: TPedidosVAResumo;
      Dados: TDadosFaturamentoVA;
      Fat: TResultadoFaturamentoVA;
      NumPed: Int64;
      O: TJSONObject;
    begin
      if not S.Conexoes.WinThorDisponivel then
        raise EErroApi.Create(422, 'A venda assistida precisa do WinThor on-line.');
      NumPed := StrToInt64Def(R.Params['numped'], 0);
      { Requisitos levantados pelo "iniciar a venda" do 2030. A conferência de RI (V) e a escolha de
        lote (T) ainda não têm tela no POS: esses pedidos continuam no caixa Windows. }
      RepoPed := TRepoPedidoVA.Create(S.Conexoes);
      try
        if RepoPed.TemItemRI(NumPed) and S.Contexto.Parametros.ValidarRI then
          raise EErroApi.Create(409, 'Pedido com retirada imediata a conferir. Finalize no caixa Windows por enquanto.');
        if RepoPed.TemProdutoComLote(NumPed) and (Length(RepoPed.ProdutosSemLote(NumPed)) > 0) then
          raise EErroApi.Create(409, 'Pedido com produto sem lote informado. Finalize no caixa Windows por enquanto.');
      finally
        RepoPed.Free;
      end;
      Serv := TServicoVendaAssistida.Create(S.Conexoes);
      try
        F := Default(TFiltroPedidosVA);
        F.NumPed := NumPed;
        Lista := Serv.ListarPendentes(S.Contexto, F);
        if Length(Lista) = 0 then
          raise EErroApi.Create(404, Format('Pedido %d não está pendente para o caixa.', [NumPed]));
        if Trim(Lista[0].CodCob) = '' then
          raise EErroApi.Create(422, 'O pedido não tem cobrança informada.');
        Dados := Default(TDadosFaturamentoVA);
        Dados.NumPed := NumPed;
        Dados.CodFuncOperador := S.Contexto.Operador.CodFunc;
        Dados.NumCheckout := S.Contexto.Parametros.NumCx;
        Dados.NumCaixaFiscal := S.Contexto.Parametros.NumCxFiscal;
        Dados.CodCob := Trim(Lista[0].CodCob);
        Dados.NumCupom := 0;
        RepoOp := TRepoOperador.Create(S.Conexoes);
        try
          Dados.NomeGuerraOperador := RepoOp.NomeGuerraWinThor(S.Contexto.Operador.CodFunc);
        finally
          RepoOp.Free;
        end;
        Fat := Serv.Faturar(S.Contexto, Dados);
      finally
        Serv.Free;
      end;
      O := TJSONObject.Create;
      O.AddPair('numPedTV8', Num(Fat.NumPedTV8));
      O.AddPair('numTransVenda', Num(Fat.NumTransVendaTV8));
      O.AddPair('numCar', Num(Fat.NumCar));
      O.AddPair('mensagem', Fat.Mensagem);
      O.AddPair('impressao', TDanfeBuilder.Comprovante(S.Contexto, 'VENDA ASSISTIDA',
        [Format('Pedido %d', [NumPed]), Lista[0].Cliente,
         Format('TV8 %d', [Fat.NumPedTV8]), Format('Transação %d', [Fat.NumTransVendaTV8]),
         Format('Valor R$ %s', [FormatFloat('#,##0.00', Lista[0].VlAtend)]), Lista[0].Cobranca,
         'A NF-e é emitida pela rotina 1452 do WinThor.']));
      Result := O;
    end);
end;

{ ---------- registro ---------- }


{ ---------- carga e espelho do SQLite do POS (venda off-line) ---------- }

function RegiaoDoCaixa(S: TSessaoTerminal): Integer;
var
  Cad: TRepoCadastros;
begin
  Cad := TRepoCadastros.Create(S.Conexoes);
  try
    Result := Cad.RegiaoPadrao;
  finally
    Cad.Free;
  end;
end;

{ F5 do POS: mesmo caminho do AtualizarDados1Click do PDV Windows (exporta o caixa, ExisteCargaPendente,
  TRepoImportacao.Importar) no GDB deste terminal. Depois o POS baixa as tabelas pelo /sync/tabelas.
  Corpo: {"forcar": true} força a carga de todos os grupos mesmo sem flag no PCCAIXA;
  {"completa": true} ativa a carga completa (como "Ativar carga completa"). }
procedure RotaCarga(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B, O: TJSONObject;
      Imp: TRepoImportacao;
      Exp: TRepoExportacao;
      Pendente: Boolean;
      Erros, ErrosExp: string;
      Log: TStringList;
    begin
      if S.VendaAberta and (Length(S.Venda.Itens) > 0) then
        raise EErroApi.Create(409, 'Existe uma venda iniciada. Finalize ou cancele a venda antes da carga.');
      if not S.Conexoes.WinThorDisponivel then
        raise EErroApi.Create(422, 'O sistema está trabalhando off-line. A carga precisa do WinThor.');
      B := Corpo(R);
      Log := TStringList.Create;
      try
        Exp := TRepoExportacao.Create(S.Conexoes, S.Contexto.Parametros);
        try
          ErrosExp := Exp.ExportarCaixa;
        finally
          Exp.Free;
        end;
        Imp := TRepoImportacao.Create(S.Conexoes, S.Contexto.Parametros);
        try
          if B.GetValue<Boolean>('completa', False) then
            Imp.AtivarCargaCompleta;
          Pendente := Imp.ExisteCargaPendente;
          if (not Pendente) and B.GetValue<Boolean>('forcar', False) then
          begin
            Imp.AtivarCargaCompleta;
            Pendente := True;
          end;
          Erros := '';
          if Pendente then
            Erros := Imp.Importar(
              procedure(const ATexto: string)
              begin
                Log.Add(ATexto);
                Writeln(Format('[carga %s] %s', [S.Serial, ATexto]));
              end);
        finally
          Imp.Free;
        end;
        O := TJSONObject.Create;
        O.AddPair('executou', TJSONBool.Create(Pendente));
        O.AddPair('erros', Trim(ErrosExp + sLineBreak + Erros));
        O.AddPair('log', Log.Text);
        Result := O;
      finally
        Log.Free;
        B.Free;
      end;
    end);
end;

procedure RotaSchemaEspelho(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      Result := SchemaEspelho(S.Conexoes, S.Contexto, RegiaoDoCaixa(S));
    end);
end;

procedure RotaTabelaEspelho(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    begin
      try
        Result := PaginaEspelho(S.Conexoes, S.Contexto, RegiaoDoCaixa(S), S.Serial, R.Params['tabela'],
          StrToIntDef(R.Query['pagina'], 0), StrToIntDef(R.Query['tamanho'], TAMANHO_PAGINA_PADRAO));
      except
        on E: EArgumentException do
          raise EErroApi.Create(404, E.Message);
      end;
    end);
end;

function ProximaNotaLocal(S: TSessaoTerminal): Integer;
var
  Q: TFDQuery;
begin
  Q := S.Conexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT COALESCE(PROXNUMAUX, 1) FROM PARAMETRO';
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

{ Tudo o que o POS precisa para vender sem o servidor, menos as tabelas: caixa, operador, formas de
  pagamento, próximo número de nota e os dados fiscais (inclusive o certificado da 535). }
procedure RotaContextoOffline(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      O, Cx, Cob: TJSONObject;
      P: TParametrosPDV;
      Forma: string;
    begin
      P := S.Contexto.Parametros;
      O := ContextoFiscalJson(S.Config, S.Contexto);
      Cx := TJSONObject.Create;
      Cx.AddPair('serial', S.Serial);
      Cx.AddPair('codfilial', P.CodFilial);
      Cx.AddPair('numcx', Num(P.NumCx));
      Cx.AddPair('numcxfiscal', Num(P.NumCxFiscal));
      Cx.AddPair('numregiao', Num(RegiaoDoCaixa(S)));
      Cx.AddPair('consumidorFinal', Num(P.ConsumidorFinal));
      Cx.AddPair('codVendedor', Num(P.CodVendedor));
      Cx.AddPair('codContCli', Num(P.CodContCli));
      Cx.AddPair('cancelarItem', P.CancelarItem);
      Cx.AddPair('cancelarVenda', P.CancelarVenda);
      Cx.AddPair('senhaSemValidacao', TJSONBool.Create(S.Config.ModoSenha = msSemValidacao));
      Cx.AddPair('proxNumNota', Num(ProximaNotaLocal(S)));
      Cx.AddPair('versaoRotina', S.Config.VersaoRotina);
      O.AddPair('caixa', Cx);
      Cob := TJSONObject.Create;
      for Forma in TArray<string>.Create('dinheiro', 'credito', 'debito', 'voucher', 'pix') do
        Cob.AddPair(Forma, Config.CodCobDaForma(Forma));
      O.AddPair('cobrancas', Cob);
      O.AddPair('horaServidor', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now));
      Result := O;
    end);
end;

function LerData(const ATexto: string; APadrao: TDateTime): TDateTime;
begin
  Result := ISO8601ToDate(ATexto, False);
  if Result <= 0 then
    Result := APadrao;
end;

procedure AjustarDataNota(S: TSessaoTerminal; ANumNota: Integer; AData: TDateTime);
var
  Q: TFDQuery;
begin
  { O TRepoVendaLocal.Gravar usa Now; a venda off-line guarda a data e a hora em que aconteceu. }
  Q := S.Conexoes.NovaQueryLocal;
  try
    S.Conexoes.Local.StartTransaction;
    try
      Q.SQL.Text := 'UPDATE NFSAID SET DTSAIDA = :D, DTENTREGA = :DH, HORAEMISSAO = :H1, HORAFIM = :H2 ' +
        'WHERE NUMNOTA = :N';
      Q.ParamByName('D').AsDateTime := DateOf(AData);
      Q.ParamByName('DH').AsDateTime := AData;
      Q.ParamByName('H1').AsString := FormatDateTime('h:n:s', AData);
      Q.ParamByName('H2').AsString := FormatDateTime('hh:nn:ss', AData);
      Q.ParamByName('N').AsInteger := ANumNota;
      Q.ExecSQL;
      S.Conexoes.Local.Commit;
    except
      S.Conexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

function NotaExistente(S: TSessaoTerminal; ANumNota: Integer; out AChave, ASituacao: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := S.Conexoes.NovaQueryLocal;
  try
    Q.SQL.Text := 'SELECT CHAVENFCE, SITUACAONFCE FROM NFSAID WHERE NUMNOTA = :N';
    Q.ParamByName('N').AsInteger := ANumNota;
    Q.Open;
    Result := not Q.IsEmpty;
    AChave := Trim(Q.Fields[0].AsString);
    ASituacao := Trim(Q.Fields[1].AsString);
  finally
    Q.Free;
  end;
end;

procedure DefinirProximaNota(S: TSessaoTerminal; ANumNota: Integer);
var
  Q: TFDQuery;
begin
  Q := S.Conexoes.NovaQueryLocal;
  try
    S.Conexoes.Local.StartTransaction;
    try
      Q.SQL.Text := 'UPDATE PARAMETRO SET PROXNUMAUX = :N';
      Q.ParamByName('N').AsInteger := ANumNota;
      Q.ExecSQL;
      S.Conexoes.Local.Commit;
    except
      S.Conexoes.Local.Rollback;
      raise;
    end;
  finally
    Q.Free;
  end;
end;

{ Venda feita off-line no POS. Grava no GDB do caixa com o mesmo número (PROXNUMAUX = número do POS
  antes do TRepoVendaLocal.Gravar), transmite o XML em contingência assinado no POS e envia ao WinThor.
  Repetir o envio da mesma nota não duplica: a resposta diz o que já estava feito. }
procedure RotaVendaOffline(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  Executar(Req, Res,
    function(S: TSessaoTerminal; R: THorseRequest): TJSONValue
    var
      B, It, Pg, NF, Cons, O: TJSONObject;
      A: TJSONValue;
      Cad: TRepoCadastros;
      Local: TRepoVendaLocal;
      Serv: TServicoVendaBalcao;
      Venda: TVendaBalcao;
      Item: TItemVenda;
      Pag: TPagamentoVenda;
      Cob: TCobranca;
      NumNota, Gravada: Integer;
      Cod, ChaveGravada, SituacaoGravada, Xml, Chave: string;
      DataVenda: TDateTime;
      ResNFCe: TResultadoNFCe;
      Envio: TEnvioNota;
      Enviada, JaExistia: Boolean;
      MsgEnvio: string;
    begin
      if S.VendaAberta and (Length(S.Venda.Itens) > 0) then
        raise EErroApi.Create(409, 'Existe uma venda on-line aberta neste caixa.');
      B := Corpo(R);
      try
        NumNota := Trunc(LerNum(B, 'numNota'));
        if NumNota <= 0 then
          raise EErroApi.Create(422, 'Número da nota inválido.');
        NF := B.GetValue('nfce') as TJSONObject;
        Xml := '';
        Chave := '';
        if NF <> nil then
        begin
          Xml := LerStr(NF, 'xml');
          Chave := LerStr(NF, 'chave');
        end;
        DataVenda := LerData(LerStr(B, 'dataHora'), Now);

        JaExistia := NotaExistente(S, NumNota, ChaveGravada, SituacaoGravada);
        if JaExistia and (ChaveGravada <> '') and (ChaveGravada <> Chave) then
          raise EErroApi.Create(409, Format('A nota %d já existe no caixa com outra chave (%s).', [NumNota, ChaveGravada]));

        if not JaExistia then
        begin
          Venda := Default(TVendaBalcao);
          Venda.CodCli := Trunc(LerNum(B, 'codCli', S.Contexto.Parametros.ConsumidorFinal));
          Venda.CodVend := Trunc(LerNum(B, 'codVend'));
          Venda.CodSup := Trunc(LerNum(B, 'codSup'));
          Venda.CodPlPag := Trunc(LerNum(B, 'codPlPag'));
          Venda.CodCob := LerStr(B, 'codCob', 'D');
          Venda.NumRegiao := Trunc(LerNum(B, 'numRegiao'));
          if Venda.NumRegiao <= 0 then
            Venda.NumRegiao := RegiaoDoCaixa(S);
          Venda.HoraInicio := LerData(LerStr(B, 'horaInicio'), DataVenda);
          Venda.VlDesconto := ArredondaValor(LerNum(B, 'desconto'));
          Venda.CodFuncLibDesc := Trunc(LerNum(B, 'codFuncLibDesc'));
          Cons := B.GetValue('consumidor') as TJSONObject;
          if (Cons <> nil) and (Trim(LerStr(Cons, 'cpf')) <> '') then
          begin
            Venda.Consumidor.Informado := True;
            Venda.Consumidor.CgcEnt := Trim(LerStr(Cons, 'cpf'));
            Venda.Consumidor.Cliente := LerStr(Cons, 'nome', 'CONSUMIDOR FINAL');
          end;

          Cad := TRepoCadastros.Create(S.Conexoes);
          try
            for A in B.GetValue('itens') as TJSONArray do
            begin
              It := A as TJSONObject;
              Item := Default(TItemVenda);
              Cod := LerStr(It, 'codbarra');
              if (Cod = '') or not Cad.BuscarProduto(Cod, S.Contexto.Parametros.CodFilial, Venda.NumRegiao, Item.Produto) then
              begin
                Cod := LerStr(It, 'codprod');
                if not Cad.BuscarProduto(Cod, S.Contexto.Parametros.CodFilial, Venda.NumRegiao, Item.Produto) then
                  raise EErroApi.Create(422, Format('Nota %d: produto %s não encontrado no caixa.', [NumNota, Cod]));
              end;
              { Preço e total como saíram na NFC-e do POS (a carga pode ter mudado o preço depois). }
              Item.Produto.PVenda := LerNum(It, 'preco', Item.Produto.PVenda);
              Item.Qtde := LerNum(It, 'qtde', 1);
              Item.Total := ArredondaValor(LerNum(It, 'total', Item.Produto.PVenda * Item.Qtde));
              Venda.Itens := Venda.Itens + [Item];
            end;
            for A in B.GetValue('pagamentos') as TJSONArray do
            begin
              Pg := A as TJSONObject;
              Pag := Default(TPagamentoVenda);
              Pag.CodCob := LerStr(Pg, 'codcob');
              if Cad.BuscarCobranca(Pag.CodCob, Cob) then
              begin
                Pag.Descricao := Cob.Descricao;
                Pag.CodCobSefaz := Cob.CodCobSefaz;
              end;
              Pag.Valor := ArredondaValor(LerNum(Pg, 'valor'));
              Pag.ValorEntregue := ArredondaValor(LerNum(Pg, 'valorEntregue', Pag.Valor));
              Pag.Troco := ArredondaValor(LerNum(Pg, 'troco'));
              Venda.Pagamentos := Venda.Pagamentos + [Pag];
            end;
          finally
            Cad.Free;
          end;
          if Length(Venda.Itens) = 0 then
            raise EErroApi.Create(422, Format('Nota %d sem itens.', [NumNota]));

          Venda.RatearRodape;
          DefinirProximaNota(S, NumNota);
          Local := TRepoVendaLocal.Create(S.Conexoes);
          try
            Gravada := Local.Gravar(S.Contexto, Venda, S.Config.VersaoRotina);
            if Gravada <> NumNota then
              raise EErroApi.Create(409, Format('O caixa gravou a nota %d no lugar da %d (número já usado). Confira o PARAMETRO.PROXNUMAUX.',
                [Gravada, NumNota]));
            if Venda.Consumidor.Informado then
              Local.GravarConsumidor(NumNota, Venda.Consumidor);
          finally
            Local.Free;
          end;
          AjustarDataNota(S, NumNota, DataVenda);
        end;

        { NFC-e em contingência: transmite o XML do POS se ainda não tem protocolo. }
        ResNFCe := Default(TResultadoNFCe);
        if (Xml <> '') and not (JaExistia and ((SituacaoGravada = '100') or (SituacaoGravada = '150'))) then
        begin
          ResNFCe := TransmitirContingencia(S.Config, S.Contexto, Xml);
          if ResNFCe.Chave = '' then
            ResNFCe.Chave := Chave;
          Local := TRepoVendaLocal.Create(S.Conexoes);
          try
            { Grava chave e QR mesmo sem autorização: a nota em contingência já vale e foi impressa; a
              transmissão é repetida pelo POS até a SEFAZ aceitar. }
            if not ResNFCe.Autorizada then
              ResNFCe.Situacao := 'CONT';
            Local.AtualizarDadosNFCe(NumNota, ResNFCe);
          finally
            Local.Free;
          end;
        end;

        Enviada := False;
        Envio := Default(TEnvioNota);
        MsgEnvio := '';
        if S.Conexoes.WinThorDisponivel then
        begin
          Serv := TServicoVendaBalcao.Create(S.Config, S.Conexoes);
          try
            try
              Envio := Serv.EnviarNota(S.Contexto, NumNota);
              Enviada := True;
            except
              on E: Exception do
                MsgEnvio := 'Não enviou ao WinThor agora: ' + E.Message + '. Vai pelo reenvio automático.';
            end;
          finally
            Serv.Free;
          end;
        end
        else
          MsgEnvio := 'WinThor off-line: a nota ficou no caixa e vai pelo reenvio automático.';

        O := TJSONObject.Create;
        O.AddPair('numNota', Num(NumNota));
        O.AddPair('jaExistia', TJSONBool.Create(JaExistia));
        O.AddPair('autorizada', TJSONBool.Create(ResNFCe.Autorizada));
        O.AddPair('protocolo', ResNFCe.Protocolo);
        O.AddPair('situacao', ResNFCe.Situacao);
        O.AddPair('mensagemNFCe', ResNFCe.Mensagem);
        O.AddPair('enviadaWinThor', TJSONBool.Create(Enviada));
        O.AddPair('numTransVenda', Num(Envio.NumTransVenda));
        O.AddPair('mensagem', MsgEnvio);
        O.AddPair('proxNumNota', Num(ProximaNotaLocal(S)));
        Result := O;
      finally
        B.Free;
      end;
    end);
end;

procedure RegistrarRotas;
begin
  Config := TApiConfig.CarregarPadrao;
  Sessoes := TGerenciadorSessoes.Create;

  THorse.Get('/status', RotaStatus);
  THorse.Post('/sessao/login', RotaLogin);
  THorse.Get('/sessao', RotaSessao);
  THorse.Post('/sessao/logout', RotaLogout);

  THorse.Post('/caixa/inicio-dia', RotaInicioDia);
  THorse.Post('/caixa/sangria', RotaSangria);
  THorse.Post('/caixa/suprimento', RotaSuprimento);
  THorse.Post('/caixa/validar-notas', RotaValidarNotas);

  THorse.Get('/produtos/:codigo', RotaProduto);
  THorse.Get('/produtos', RotaBuscarProdutos);

  THorse.Post('/vendas', RotaNovaVenda);
  THorse.Get('/vendas/atual', RotaVendaAtual);
  THorse.Delete('/vendas/atual', RotaCancelarVenda);
  THorse.Post('/vendas/atual/itens', RotaAdicionarItem);
  THorse.Put('/vendas/atual/itens/:seq', RotaAlterarItem);
  THorse.Delete('/vendas/atual/itens/:seq', RotaCancelarItem);
  THorse.Put('/vendas/atual/consumidor', RotaConsumidor);
  THorse.Post('/vendas/atual/desconto', RotaDesconto);
  THorse.Post('/vendas/atual/pagamentos', RotaPagamento);
  THorse.Post('/vendas/atual/pix', RotaCriarPix);
  THorse.Get('/vendas/atual/pix', RotaStatusPix);
  THorse.Post('/vendas/atual/finalizar', RotaFinalizar);
  THorse.Get('/nfce/ultima', RotaSegundaVia);

  THorse.Post('/sync/carga', RotaCarga);
  THorse.Get('/sync/schema', RotaSchemaEspelho);
  THorse.Get('/sync/tabelas/:tabela', RotaTabelaEspelho);
  THorse.Get('/sync/contexto', RotaContextoOffline);
  THorse.Post('/sync/vendas', RotaVendaOffline);

  THorse.Get('/va/pedidos', RotaPedidosVA);
  THorse.Get('/va/pedidos/:numped', RotaItensVA);
  THorse.Post('/va/pedidos/:numped/faturar', RotaFaturarVA);
end;

function PortaServidor: Integer;
begin
  Result := Config.Porta;
end;

procedure ReenviarNotasPendentes;
begin
  { O "W" automático: a cada rodada, um terminal livre de cada vez reenvia ao WinThor as notas do
    dia que ficaram off-line. Um de cada vez para não disputar o PCCONSUM (os números do Oracle já
    são reservados com FOR UPDATE, como em vários caixas Windows). }
  if Sessoes = nil then
    Exit;
  Sessoes.ParaCadaLivre(
    procedure(S: TSessaoTerminal)
    var
      Serv: TServicoVendaBalcao;
      Resumo: TResumoValidaNotas;
    begin
      CoInitialize(nil);
      try
        try
          if not S.Conexoes.WinThorDisponivel then
            Exit;
          Serv := TServicoVendaBalcao.Create(S.Config, S.Conexoes);
          try
            Resumo := Serv.ValidarNotas(S.Contexto, Date, Date);
          finally
            Serv.Free;
          end;
          if (Resumo.Enviadas > 0) or (Resumo.Erros > 0) then
            Writeln(Format('[%s] reenvio WinThor terminal %s: %d enviadas, %d erros',
              [FormatDateTime('hh:nn', Now), S.Serial, Resumo.Enviadas, Resumo.Erros]));
        except
          on E: Exception do
            Writeln(Format('[%s] reenvio WinThor terminal %s falhou: %s',
              [FormatDateTime('hh:nn', Now), S.Serial, E.Message]));
        end;
      finally
        CoUninitialize;
      end;
    end);
end;

procedure ExpirarSessoes;
begin
  if Sessoes <> nil then
    Sessoes.ExpirarOciosas(HORAS_SESSAO_OCIOSA);
end;

initialization

finalization
  Sessoes.Free;
  Config.Free;

end.
