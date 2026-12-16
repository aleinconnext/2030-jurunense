program TesteNFCe535;

{ Harness: espelho cert 535 + venda balcão com emissão NFC-e (SEFAZ homologação).
  Uso (pasta bin): TesteNFCe535.exe [codbarra]
  Autorizado pelo usuário em 16/12/2026 ("execute e faça os testes"). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Vcl.Forms,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  uPDV.Tipos in 'dominio\uPDV.Tipos.pas',
  uPDV.Venda in 'dominio\uPDV.Venda.pas',
  uPDV.Config in 'infra\uPDV.Config.pas',
  uPDV.Conexoes in 'infra\uPDV.Conexoes.pas',
  uPDV.Repo.Parametros in 'repositorios\uPDV.Repo.Parametros.pas',
  uPDV.Repo.Operador in 'repositorios\uPDV.Repo.Operador.pas',
  uPDV.Repo.Cadastros in 'repositorios\uPDV.Repo.Cadastros.pas',
  uPDV.Repo.Caixa in 'repositorios\uPDV.Repo.Caixa.pas',
  uPDV.Repo.VendaLocal in 'repositorios\uPDV.Repo.VendaLocal.pas',
  uPDV.Repo.VendaWinThor in 'repositorios\uPDV.Repo.VendaWinThor.pas',
  uPDV.Servico.Login in 'servicos\uPDV.Servico.Login.pas',
  uPDV.Servico.NFCe in 'servicos\uPDV.Servico.NFCe.pas',
  uPDV.Servico.VendaBalcao in 'servicos\uPDV.Servico.VendaBalcao.pas',
  uPDV.UI.Danfe in 'ui\uPDV.UI.Danfe.pas';

var
  Config: TPDVConfig;
  Conexoes: TConexoes;
  Login: TServicoLogin;
  Contexto: TContextoPDV;
  Cad: TRepoCadastros;
  Caixa: TRepoCaixa;
  SvcNFCe: TServicoNFCe;
  Prod: TProdutoVenda;
  Cob: TCobranca;
  Venda: TVendaBalcao;
  Item: TItemVenda;
  Pag: TPagamentoVenda;
  Svc: TServicoVendaBalcao;
  Res: TResultadoVendaBalcao;
  Q: TFDQuery;
  CodBarra: string;
  CodFunc: Integer;
  Senha: string;
  Pfx: string;
begin
  try
    Application.Initialize;
    CodBarra := '7899589830886';
    CodFunc := 50;
    Senha := 'SEV2018';
    if ParamCount >= 1 then
      CodBarra := ParamStr(1);

    Writeln('=== TesteNFCe535 16/12/2026 ===');
    Config := TPDVConfig.Create(ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config.Carregar;
    Writeln('PathSchemas=', Config.NFCe.PathSchemas,
      ' existe=', BoolToStr(DirectoryExists(Config.NFCe.PathSchemas), True));
    Writeln('Habilitado.ini=', BoolToStr(Config.NFCe.Habilitado, True),
      ' Ambiente.ini=', Config.NFCe.Ambiente);

    Conexoes := TConexoes.Create(Config);
    try
      Conexoes.ConectarLocal;
      Writeln('Firebird: OK');
      Conexoes.ConectarWinThor;
      Writeln('Oracle: OK');

      Login := TServicoLogin.Create(Config, Conexoes);
      try
        Contexto := Login.Autenticar(CodFunc, Senha);
      finally
        Login.Free;
      end;
      Writeln(Format('Login OK filial=%s CNPJ=%s Cert535=%s A1=%d bytes IdCSC=%s',
        [Contexto.Parametros.CodFilial, Contexto.Parametros.CpfCnpj,
         BoolToStr(Contexto.Parametros.Certificado535Pronto, True),
         Length(Contexto.Parametros.CertificadoA1),
         Contexto.Parametros.IdTokenCertificadoA1]));

      SvcNFCe := TServicoNFCe.Create(Config);
      try
        Writeln('Status NFC-e: ', SvcNFCe.StatusConfiguracao(Contexto.Parametros));
      finally
        SvcNFCe.Free;
      end;

      if not Contexto.Parametros.Certificado535Pronto then
        raise Exception.Create('Certificado da rotina 535 nao carregou — abortando emissao.');

      Caixa := TRepoCaixa.Create(Conexoes);
      try
        Caixa.RegistrarInicioDia(Contexto);
      finally
        Caixa.Free;
      end;

      Cad := TRepoCadastros.Create(Conexoes);
      try
        if not Cad.BuscarProduto(CodBarra, Contexto.Parametros.CodFilial,
          Cad.RegiaoPadrao, Prod) then
          raise Exception.Create('Produto nao encontrado: ' + CodBarra);
        Writeln(Format('Produto: %d %s R$ %s',
          [Prod.CodProd, Prod.Descricao, FormatFloat(',0.00', Prod.PVenda)]));

        if not Cad.BuscarCobranca('D', Cob) then
        begin
          Cob.CodCob := 'D';
          Cob.Descricao := 'DINHEIRO';
          Cob.CodCobSefaz := '01';
        end;

        Venda := Default(TVendaBalcao);
        Venda.CodCli := Contexto.Parametros.ConsumidorFinal;
        if Venda.CodCli <= 0 then
          Venda.CodCli := 1;
        Venda.CodVend := Contexto.Parametros.CodVendedor;
        if Venda.CodVend <= 0 then
          Venda.CodVend := 103;
        Venda.CodSup := Cad.SupervisorDoVendedor(Venda.CodVend);
        Venda.CodPlPag := 1;
        Venda.CodCob := 'D';
        Venda.NumRegiao := Cad.RegiaoPadrao;
        Venda.HoraInicio := Now;

        Item := Default(TItemVenda);
        Item.Produto := Prod;
        Item.Qtde := 1;
        Item.Total := Prod.PVenda;
        SetLength(Venda.Itens, 1);
        Venda.Itens[0] := Item;

        Pag := Default(TPagamentoVenda);
        Pag.CodCob := Cob.CodCob;
        Pag.Descricao := Cob.Descricao;
        Pag.CodCobSefaz := Cob.CodCobSefaz;
        Pag.Valor := Venda.Total;
        Pag.ValorEntregue := Venda.Total;
        SetLength(Venda.Pagamentos, 1);
        Venda.Pagamentos[0] := Pag;

        Writeln(Format('Finalizando venda R$ %s (dinheiro) com NFC-e 535...',
          [FormatFloat(',0.00', Venda.Total)]));

        Svc := TServicoVendaBalcao.Create(Config, Conexoes);
        try
          Res := Svc.Finalizar(Contexto, Venda);
        finally
          Svc.Free;
        end;
      finally
        Cad.Free;
      end;

      Writeln('--- Resultado ---');
      Writeln('NumNota=', Res.NumNota);
      Writeln('WinThor=', BoolToStr(Res.EnviadaWinThor, True),
        ' NTV=', Res.NumTransVenda, ' Ped=', Res.NumPed);
      Writeln('MsgEnvio=', Res.MensagemEnvio);
      Writeln('NFCe.Tentou=', BoolToStr(Res.NFCe.TentouEmitir, True));
      Writeln('NFCe.Autorizada=', BoolToStr(Res.NFCe.Autorizada, True));
      Writeln('NFCe.Chave=', Res.NFCe.Chave);
      Writeln('NFCe.Protocolo=', Res.NFCe.Protocolo);
      Writeln('NFCe.Situacao=', Res.NFCe.Situacao);
      Writeln('NFCe.Xml=', Res.NFCe.XmlPath);
      Writeln('NFCe.Msg=', Res.NFCe.Mensagem);

      Q := Conexoes.NovaQueryLocal;
      try
        Q.SQL.Text :=
          'SELECT NUMNOTA, VLTOTAL, CHAVENFCE, PROTOCOLONFCE, SITUACAONFCE, AMBIENTE, ' +
          '       CODSITUACAONFCE, JAVALIDOU, NUMTRANSVENDA ' +
          '  FROM NFSAID WHERE NUMNOTA = :N';
        Q.ParamByName('N').AsInteger := Res.NumNota;
        Q.Open;
        if Q.IsEmpty then
          Writeln('NFSAID: nota nao encontrada')
        else
          Writeln(Format(
            'NFSAID: nota=%d total=%s chave=%s prot=%s sit=%s amb=%s javalidou=%s ntv=%s',
            [Q.FieldByName('NUMNOTA').AsInteger,
             FormatFloat(',0.00', Q.FieldByName('VLTOTAL').AsCurrency),
             Q.FieldByName('CHAVENFCE').AsString,
             Q.FieldByName('PROTOCOLONFCE').AsString,
             Q.FieldByName('SITUACAONFCE').AsString,
             Q.FieldByName('AMBIENTE').AsString,
             Q.FieldByName('JAVALIDOU').AsString,
             Q.FieldByName('NUMTRANSVENDA').AsString]));
      finally
        Q.Free;
      end;

      Pfx := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'Certificado');
      Writeln('Pasta Certificado: ', Pfx);
      if DirectoryExists(Pfx) then
        Writeln('(verifique *_A1.pfx gerado na emissao)');

      if Res.NFCe.Autorizada then
        Writeln('=== FIM OK — NFC-e AUTORIZADA ===')
      else if Res.NFCe.TentouEmitir then
      begin
        Writeln('=== FIM — emissao tentada sem autorizacao (ver Msg) ===');
        Halt(3);
      end
      else
      begin
        Writeln('=== FIM — nao tentou emitir ===');
        Halt(4);
      end;
    finally
      Conexoes.Free;
      Config.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.ClassName, ' - ', E.Message);
      Halt(2);
    end;
  end;
end.
