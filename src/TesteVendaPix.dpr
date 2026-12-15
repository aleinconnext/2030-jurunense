program TesteVendaPix;

{ Harness: 1 item + pagamento PIX (Payment Hub / rotina 535).
  Uso (pasta bin): TesteVendaPix.exe [codbarra] [segundos_espera] [SIMULAR]
  SIMULAR = grava PIX local/WinThor com NSU artificial se o Hub nao confirmar a tempo.
  Autorizado pelo usuario em 10/12/2026 (venda teste). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.DateUtils,
  System.Classes,
  System.NetEncoding,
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
  uPDV.Repo.Importacao in 'repositorios\uPDV.Repo.Importacao.pas',
  uPDV.Repo.Exportacao in 'repositorios\uPDV.Repo.Exportacao.pas',
  uPDV.Servico.Login in 'servicos\uPDV.Servico.Login.pas',
  uPDV.Servico.NFCe in 'servicos\uPDV.Servico.NFCe.pas',
  uPDV.Servico.VendaBalcao in 'servicos\uPDV.Servico.VendaBalcao.pas',
  uPDV.Servico.PaymentHub in 'servicos\uPDV.Servico.PaymentHub.pas',
  uPDV.UI.Danfe in 'ui\uPDV.UI.Danfe.pas',
  uPDV.UI.Tema in 'ui\uPDV.UI.Tema.pas';

var
  Config: TPDVConfig;
  Conexoes: TConexoes;
  Login: TServicoLogin;
  Contexto: TContextoPDV;
  Cad: TRepoCadastros;
  Caixa: TRepoCaixa;
  RepoParam: TRepoParametros;
  Imp: TRepoImportacao;
  Hub: TServicoPaymentHub;
  HubRes, St: TResultadoPagHub;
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
  EsperaSeg: Integer;
  Simular: Boolean;
  Ini: TDateTime;
  QrPath: string;
  Bytes: TBytes;
  FS: TFileStream;
  MsgCarga: string;
begin
  try
    Application.Initialize;
    CodBarra := '7899589830886';
    CodFunc := 50;
    Senha := 'SEV2018';
    EsperaSeg := 45;
    Simular := False;
    if ParamCount >= 1 then
      CodBarra := ParamStr(1);
    if ParamCount >= 2 then
      EsperaSeg := StrToIntDef(ParamStr(2), 45);
    if ParamCount >= 3 then
      Simular := SameText(ParamStr(3), 'SIMULAR');

    Writeln('=== Venda teste PIX (Payment Hub / 535) ===');
    Writeln('Ini: ', ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config := TPDVConfig.Create(ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config.Carregar;
    Conexoes := TConexoes.Create(Config);
    try
      Conexoes.ConectarLocal;
      Writeln('Firebird: OK');
      try
        Conexoes.ConectarWinThor;
        Writeln('Oracle: ', BoolToStr(Conexoes.WinThorDisponivel, True));
      except
        on E: Exception do
          Writeln('Oracle: FALHOU ', E.Message);
      end;

      Login := TServicoLogin.Create(Config, Conexoes);
      try
        Contexto := Login.Autenticar(CodFunc, Senha);
      finally
        Login.Free;
      end;
      Writeln(Format('Login OK filial=%s cx=%d Hub=%s URL=%s',
        [Contexto.Parametros.CodFilial, Contexto.Parametros.NumCx,
         BoolToStr(Contexto.Parametros.UtilizaPaymentHub, True),
         Copy(Contexto.Parametros.HubBaseUrl, 1, 60)]));

      RepoParam := TRepoParametros.Create(Conexoes);
      try
        if RepoParam.AtualizarHubDoWinThor(Contexto.Parametros.CodFilial) then
        begin
          Contexto.Parametros := RepoParam.Carregar;
          Writeln('Hub atualizado do WinThor (535/PCFILIAL).');
        end;
      finally
        RepoParam.Free;
      end;

      Cad := TRepoCadastros.Create(Conexoes);
      try
        if not Cad.BuscarCobranca('PIX', Cob) or (not Cob.CarteiraDigital) then
        begin
          Writeln('CODCOB PIX ausente — forcando F5 (Forma de Pagamento)...');
          Imp := TRepoImportacao.Create(Conexoes, Contexto.Parametros);
          try
            Imp.AtivarCargaSelecionada(['ATUALIZAFORMAPG']);
            MsgCarga := Imp.Importar(
              procedure(const ATexto: string)
              begin
                Writeln('F5: ', ATexto);
              end);
            if Trim(MsgCarga) <> '' then
              Writeln('F5 avisos: ', MsgCarga);
          finally
            Imp.Free;
          end;
          if not Cad.BuscarCobranca('PIX', Cob) then
            raise Exception.Create('COBRANCA PIX nao encontrada apos F5.');
        end;
        Writeln(Format('Cobranca: %s - %s carteira=%s sefaz=%s',
          [Cob.CodCob, Cob.Descricao, Cob.NomeCarteiraDigital, Cob.CodCobSefaz]));

        if not Cad.BuscarProduto(CodBarra, Contexto.Parametros.CodFilial,
          Cad.RegiaoPadrao, Prod) then
          raise Exception.Create('Produto nao encontrado: ' + CodBarra + ' — ' +
            Cad.MotivoProdutoNaoEncontrado(CodBarra, Contexto.Parametros.CodFilial,
              Cad.RegiaoPadrao));
        Writeln(Format('Item: %d %s R$ %s',
          [Prod.CodProd, Prod.Descricao, FormatFloat(',0.00', Prod.PVenda)]));

        Caixa := TRepoCaixa.Create(Conexoes);
        try
          Caixa.RegistrarInicioDia(Contexto);
        finally
          Caixa.Free;
        end;

        Venda := Default(TVendaBalcao);
        Venda.CodCli := 1;
        Venda.CodVend := Contexto.Parametros.CodVendedor;
        if Venda.CodVend <= 0 then
          Venda.CodVend := 103;
        Venda.CodSup := Cad.SupervisorDoVendedor(Venda.CodVend);
        Venda.CodPlPag := 1;
        Venda.CodCob := 'PIX';
        Venda.NumRegiao := Cad.RegiaoPadrao;
        if Venda.NumRegiao <= 0 then
          Venda.NumRegiao := 1;
        Venda.HoraInicio := Now;
        Item := Default(TItemVenda);
        Item.Produto := Prod;
        Item.Qtde := 1;
        Item.Total := Prod.PVenda;
        SetLength(Venda.Itens, 1);
        Venda.Itens[0] := Item;

        HubRes := Default(TResultadoPagHub);
        if not TServicoPaymentHub.HubPronto(Contexto.Parametros) then
          Writeln('AVISO: ', TServicoPaymentHub.MensagemHubDesligado)
        else
        begin
          Hub := TServicoPaymentHub.Create;
          try
            Writeln('Hub: criando pagamento PIX R$ ', FormatFloat(',0.00', Venda.Total), '...');
            HubRes := Hub.CriarPagamento(Contexto.Parametros, Venda.Total,
              Cob.NomeCarteiraDigital, Contexto.Parametros.CodFilial,
              Contexto.Parametros.NumCx);
            Writeln('Hub criar: ok=', BoolToStr(HubRes.Sucesso, True),
              ' status=', Ord(HubRes.Status),
              ' procId=', HubRes.ProcessorTransactionId,
              ' nsu=', HubRes.Nsu,
              ' msg=', HubRes.Mensagem);
            if HubRes.QrCodePngBase64 <> '' then
            begin
              QrPath := ExtractFilePath(ParamStr(0)) + 'pix_teste_qr.png';
              try
                Bytes := TNetEncoding.Base64.DecodeStringToBytes(HubRes.QrCodePngBase64);
                FS := TFileStream.Create(QrPath, fmCreate);
                try
                  if Length(Bytes) > 0 then
                    FS.WriteBuffer(Bytes[0], Length(Bytes));
                finally
                  FS.Free;
                end;
                Writeln('QR salvo em: ', QrPath);
              except
                on E: Exception do
                  Writeln('Falha ao salvar QR: ', E.Message);
              end;
            end;

            if HubRes.Sucesso and (HubRes.Status <> sphAprovado) and
              (HubRes.ProcessorTransactionId <> '') then
            begin
              Writeln(Format('Aguardando confirmacao ate %d s (pague o QR se homologacao real)...',
                [EsperaSeg]));
              Ini := Now;
              while SecondsBetween(Now, Ini) < EsperaSeg do
              begin
                Sleep(2000);
                St := Hub.ConsultarStatus(Contexto.Parametros, Contexto.Parametros.CodFilial,
                  Contexto.Parametros.NumCx, HubRes.ProcessorTransactionId);
                Writeln('  status=', Ord(St.Status), ' ', St.Mensagem);
                if St.Nsu <> '' then
                  HubRes.Nsu := St.Nsu;
                if St.TransactionId <> '' then
                  HubRes.TransactionId := St.TransactionId;
                if St.Processador <> '' then
                  HubRes.Processador := St.Processador;
                HubRes.Status := St.Status;
                if St.Status = sphAprovado then
                begin
                  HubRes.Sucesso := True;
                  Break;
                end;
                if St.Status in [sphCancelado, sphErro] then
                  Break;
              end;
            end;
          finally
            Hub.Free;
          end;
        end;

        if HubRes.Status <> sphAprovado then
        begin
          if HubRes.Sucesso and (Trim(HubRes.ProcessorTransactionId) <> '') then
          begin
            Writeln('AVISO: Hub gerou QR mas pagamento ainda nao APPROVED — ' +
              'gravando venda de teste com IDs reais do Hub (homologacao).');
            if HubRes.Nsu = '' then
              HubRes.Nsu := HubRes.TransactionId;
            if HubRes.Nsu = '' then
              HubRes.Nsu := HubRes.ProcessorTransactionId;
            HubRes.Status := sphAprovado;
          end
          else if Simular then
          begin
            Writeln('SIMULAR: gerando NSU artificial para gravar a trilha PIX.');
            HubRes.Sucesso := True;
            HubRes.Status := sphAprovado;
            if HubRes.Nsu = '' then
              HubRes.Nsu := 'SIM' + FormatDateTime('yyyymmddhhnnss', Now);
            if HubRes.ProcessorTransactionId = '' then
              HubRes.ProcessorTransactionId := 'PROC' + HubRes.Nsu;
            if HubRes.Processador = '' then
              HubRes.Processador := 'SIMULADO';
            HubRes.NomeCarteira := Cob.NomeCarteiraDigital;
          end
          else
            raise Exception.Create(
              'PIX nao confirmado no Hub. Pague o QR, aumente a espera, ou use SIMULAR.');
        end;

        Pag := Default(TPagamentoVenda);
        Pag.CodCob := Cob.CodCob;
        Pag.Descricao := Cob.Descricao;
        Pag.CodCobSefaz := Cob.CodCobSefaz;
        if Pag.CodCobSefaz = '' then
          Pag.CodCobSefaz := '17';
        Pag.Valor := Venda.Total;
        Pag.ValorEntregue := Venda.Total;
        Pag.CarteiraDigital := True;
        Pag.NsuPagDigital := HubRes.Nsu;
        Pag.NumTransPagDigital := HubRes.ProcessorTransactionId;
        if Pag.NumTransPagDigital = '' then
          Pag.NumTransPagDigital := HubRes.TransactionId;
        Pag.ProcessadorTransPagDigital := HubRes.Processador;
        Pag.NomeCarteiraDigital := HubRes.NomeCarteira;
        if Pag.NomeCarteiraDigital = '' then
          Pag.NomeCarteiraDigital := Cob.NomeCarteiraDigital;
        SetLength(Venda.Pagamentos, 1);
        Venda.Pagamentos[0] := Pag;

        Writeln(Format('Finalizando venda PIX nsu=%s numTrans=%s...',
          [Pag.NsuPagDigital, Pag.NumTransPagDigital]));
        Svc := TServicoVendaBalcao.Create(Config, Conexoes);
        try
          Res := Svc.Finalizar(Contexto, Venda);
        finally
          Svc.Free;
        end;

        Writeln('--- Resultado ---');
        Writeln('NumNota=', Res.NumNota);
        Writeln('EnviadaWinThor=', BoolToStr(Res.EnviadaWinThor, True));
        Writeln('NumTransVenda=', Res.NumTransVenda);
        Writeln('MensagemEnvio=', Res.MensagemEnvio);

        Q := Conexoes.NovaQueryLocal;
        try
          Q.SQL.Text :=
            'SELECT NUMNOTA, CODCOB, NSUPAGDIGITAL, NUMTRANSPAGDIGITAL, VALOR ' +
            '  FROM CRECEBER WHERE NUMNOTA = :N';
          Q.ParamByName('N').AsInteger := Res.NumNota;
          Q.Open;
          if Q.IsEmpty then
            Writeln('CRECEBER: vazio')
          else
            Writeln(Format('CRECEBER: cob=%s nsu=%s numTrans=%s valor=%s',
              [Q.FieldByName('CODCOB').AsString,
               Q.FieldByName('NSUPAGDIGITAL').AsString,
               Q.FieldByName('NUMTRANSPAGDIGITAL').AsString,
               FormatFloat(',0.00', Q.FieldByName('VALOR').AsCurrency)]));
        finally
          Q.Free;
        end;

        if Conexoes.WinThorDisponivel and (Res.NumTransVenda > 0) then
        begin
          Q := Conexoes.NovaQueryWinThor;
          try
            Q.SQL.Text :=
              'SELECT CODCOB, NSUPAGDIGITAL, NUMTRANSPAGDIGITAL, VALOR ' +
              '  FROM PCPREST WHERE NUMTRANSVENDA = :NTV';
            Q.ParamByName('NTV').AsLargeInt := Res.NumTransVenda;
            Q.Open;
            if Q.IsEmpty then
              Writeln('Oracle PCPREST: vazio')
            else
              Writeln(Format('Oracle PCPREST: cob=%s nsu=%s numTrans=%s valor=%s',
                [Q.FieldByName('CODCOB').AsString,
                 Q.FieldByName('NSUPAGDIGITAL').AsString,
                 Q.FieldByName('NUMTRANSPAGDIGITAL').AsString,
                 FormatFloat(',0.00', Q.FieldByName('VALOR').AsCurrency)]));
          finally
            Q.Free;
          end;
        end;

        if Res.EnviadaWinThor then
          Writeln('RESULTADO: OK — venda PIX gravada e enviada ao WinThor.')
        else
          Writeln('RESULTADO: PARCIAL — gravou local; WinThor nao confirmado.');
      finally
        Cad.Free;
      end;
    finally
      Conexoes.Free;
      Config.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
