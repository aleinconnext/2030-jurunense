program TesteFechamento;

{ Harness de console: mesma trilha do fechamento (S) → TServicoVendaBalcao.Finalizar
  + simulação de DANFE NFC-e na impressora térmica (sem SEFAZ se Habilitado=N).
  Uso (pasta bin): TesteFechamento.exe [codbarra] [codfunc] [senha] [impressora]
  Autorizado pelo usuário em 10/12/2026. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Math,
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
  IniDia: TResultadoInicioDia;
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
  Impressora: string;
  Barras: TArray<string>;
  I: Integer;
  NItens: Integer;
begin
  try
    Application.Initialize;
    CodBarra := '7899589830886'; // AGUARRAS 900ML CODPROD 28
    CodFunc := 50;
    Senha := 'SEV2018';
    Impressora := 'Tanca TP-620';
    { SOIMPRESSAO = só imprime DANFE simulado (sem gravar venda).
      Uso: TesteFechamento.exe SOIMPRESSAO [impressora]
      Monta 4 itens reais do Firebird e manda para a térmica. }
    if (ParamCount >= 1) and SameText(ParamStr(1), 'SOIMPRESSAO') then
    begin
      if ParamCount >= 2 then
        Impressora := ParamStr(2);
      Writeln('=== So impressao DANFE simulado (4 itens) ===');
      Writeln('Ini: ', ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
      Config := TPDVConfig.Create(ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
      Config.Carregar;
      Conexoes := TConexoes.Create(Config);
      try
        Conexoes.ConectarLocal;
        Login := TServicoLogin.Create(Config, Conexoes);
        try
          Contexto := Login.Autenticar(CodFunc, Senha);
        finally
          Login.Free;
        end;
        Cad := TRepoCadastros.Create(Conexoes);
        try
          Barras := TArray<string>.Create(
            '7899589830886',   { AGUARRAS 900ML }
            '7891009798400',   { MARTELETE SKIL }
            '7891009833293',   { SERRA CIRCULAR }
            '7899425573595');  { MOTOBOMBA }
          Venda := Default(TVendaBalcao);
          Venda.CodCli := 1;
          Venda.CodVend := Contexto.Parametros.CodVendedor;
          if Venda.CodVend <= 0 then
            Venda.CodVend := 103;
          Venda.CodPlPag := 1;
          Venda.CodCob := 'D';
          Venda.NumRegiao := Cad.RegiaoPadrao;
          Venda.HoraInicio := Now;
          SetLength(Venda.Itens, 0);
          for I := 0 to High(Barras) do
          begin
            if not Cad.BuscarProduto(Barras[I], Contexto.Parametros.CodFilial,
              Cad.RegiaoPadrao, Prod) then
            begin
              Writeln('Ignorado (sem preco/regiao): ', Barras[I]);
              Continue;
            end;
            Item := Default(TItemVenda);
            Item.Produto := Prod;
            Item.Qtde := 1;
            Item.Total := Prod.PVenda;
            NItens := Length(Venda.Itens);
            SetLength(Venda.Itens, NItens + 1);
            Venda.Itens[NItens] := Item;
            Writeln(Format('Item %d: %d %s R$ %s',
              [NItens + 1, Prod.CodProd, Prod.Descricao, FormatFloat(',0.00', Prod.PVenda)]));
          end;
          if Length(Venda.Itens) = 0 then
            raise Exception.Create('Nenhum produto valido para simular o DANFE.');
          Pag := Default(TPagamentoVenda);
          Pag.CodCob := 'D';
          Pag.Descricao := 'DINHEIRO';
          Pag.Valor := Venda.Total;
          Pag.ValorEntregue := Venda.Total;
          SetLength(Venda.Pagamentos, 1);
          Venda.Pagamentos[0] := Pag;
          Writeln(Format('Total: R$ %s | Impressora: %s',
            [FormatFloat(',0.00', Venda.Total), Impressora]));
          TFrmDanfe.ImprimirSimuladoBobina(Config, Contexto, Venda, 128560, Impressora);
          Writeln('DANFE: job enviado com ', Length(Venda.Itens), ' itens.');
        finally
          Cad.Free;
        end;
      finally
        Conexoes.Free;
        Config.Free;
      end;
      Exit;
    end;
    if ParamCount >= 1 then
      CodBarra := ParamStr(1);
    if ParamCount >= 2 then
      CodFunc := StrToIntDef(ParamStr(2), 50);
    if ParamCount >= 3 then
      Senha := ParamStr(3);
    if ParamCount >= 4 then
      Impressora := ParamStr(4);

    Writeln('=== Teste Fechamento PDV -> WinThor ===');
    { Usa o mesmo PDV2030.ini do executavel principal (nao versionar). }
    Writeln('Ini: ', ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config := TPDVConfig.Create(ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config.Carregar;
    Conexoes := TConexoes.Create(Config);
    try
      Conexoes.ConectarLocal;
      Writeln('Firebird: OK');
      try
        Conexoes.ConectarWinThor;
        Writeln('Oracle WinThor: ', BoolToStr(Conexoes.WinThorDisponivel, True));
      except
        on E: Exception do
          Writeln('Oracle WinThor: FALHOU ', E.Message);
      end;

      Login := TServicoLogin.Create(Config, Conexoes);
      try
        Contexto := Login.Autenticar(CodFunc, Senha);
      finally
        Login.Free;
      end;
      Writeln(Format('Login OK — func=%d caixa=%d filial=%s',
        [Contexto.Operador.CodFunc, Contexto.Parametros.NumCx, Contexto.Parametros.CodFilial]));

      Caixa := TRepoCaixa.Create(Conexoes);
      try
        IniDia := Caixa.RegistrarInicioDia(Contexto);
        Writeln(Format('Inicio do dia: gravouLocal=%s winthor=%s msg=%s',
          [BoolToStr(IniDia.GravouLocal, True), BoolToStr(IniDia.WinThorAtualizado, True),
           IniDia.MensagemWinThor]));
      finally
        Caixa.Free;
      end;

      Cad := TRepoCadastros.Create(Conexoes);
      try
        if not Cad.BuscarProduto(CodBarra, Contexto.Parametros.CodFilial,
          Cad.RegiaoPadrao, Prod) then
          raise Exception.Create('Produto nao encontrado: ' + CodBarra + ' — ' +
            Cad.MotivoProdutoNaoEncontrado(CodBarra, Contexto.Parametros.CodFilial,
              Cad.RegiaoPadrao));
        Writeln(Format('Produto: %d %s R$ %s',
          [Prod.CodProd, Prod.Descricao, FormatFloat(',0.00', Prod.PVenda)]));

        if not Cad.BuscarCobranca('D', Cob) then
        begin
          Cob.CodCob := 'D';
          Cob.Descricao := 'DINHEIRO';
          Cob.CodCobSefaz := '01';
        end;

        Venda := Default(TVendaBalcao);
        Venda.CodCli := 1;
        Venda.CodVend := Contexto.Parametros.CodVendedor;
        if Venda.CodVend <= 0 then
          Venda.CodVend := 103;
        Venda.CodSup := Cad.SupervisorDoVendedor(Venda.CodVend);
        Venda.CodPlPag := 1;
        Venda.CodCob := 'D';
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

        Pag := Default(TPagamentoVenda);
        Pag.CodCob := Cob.CodCob;
        Pag.Descricao := Cob.Descricao;
        Pag.CodCobSefaz := Cob.CodCobSefaz;
        Pag.Valor := Venda.Total;
        Pag.ValorEntregue := Venda.Total;
        Pag.Troco := 0;
        SetLength(Venda.Pagamentos, 1);
        Venda.Pagamentos[0] := Pag;

        Writeln(Format('Total venda: R$ %s (dinheiro)', [FormatFloat(',0.00', Venda.Total)]));

        Svc := TServicoVendaBalcao.Create(Config, Conexoes);
        try
          Res := Svc.Finalizar(Contexto, Venda);
        finally
          Svc.Free;
        end;

        Writeln('--- Resultado Finalizar ---');
        Writeln('NumNota=', Res.NumNota);
        Writeln('Troco=', FormatFloat(',0.00', Res.Troco));
        Writeln('EnviadaWinThor=', BoolToStr(Res.EnviadaWinThor, True));
        Writeln('NumTransVenda=', Res.NumTransVenda);
        Writeln('NumPed=', Res.NumPed);
        Writeln('MensagemEnvio=', Res.MensagemEnvio);
        Writeln('NFCe.Tentou=', BoolToStr(Res.NFCe.TentouEmitir, True),
          ' Autorizada=', BoolToStr(Res.NFCe.Autorizada, True),
          ' Msg=', Res.NFCe.Mensagem);

        Q := Conexoes.NovaQueryLocal;
        try
          Q.SQL.Text :=
            'SELECT NUMNOTA, VLTOTAL, CODCOB, JAVALIDOU, NUMTRANSVENDA, DTSAIDA ' +
            'FROM NFSAID WHERE NUMNOTA = :N';
          Q.ParamByName('N').AsInteger := Res.NumNota;
          Q.Open;
          if Q.IsEmpty then
            Writeln('Firebird NFSAID: NAO ACHOU nota ', Res.NumNota)
          else
            Writeln(Format('Firebird NFSAID: nota=%d total=%s cob=%s javalidou=%s ntv=%s',
              [Q.FieldByName('NUMNOTA').AsInteger,
               FormatFloat(',0.00', Q.FieldByName('VLTOTAL').AsCurrency),
               Q.FieldByName('CODCOB').AsString,
               Q.FieldByName('JAVALIDOU').AsString,
               Q.FieldByName('NUMTRANSVENDA').AsString]));
        finally
          Q.Free;
        end;

        if Conexoes.WinThorDisponivel and (Res.NumTransVenda > 0) then
        begin
          Q := Conexoes.NovaQueryWinThor;
          try
            Q.SQL.Text :=
              'SELECT NUMTRANSVENDA, NUMNOTA, NUMPED, VLTOTAL, CODCOB, CAIXA, CODFILIAL ' +
              'FROM PCNFSAID WHERE NUMTRANSVENDA = :NTV';
            Q.ParamByName('NTV').AsLargeInt := Res.NumTransVenda;
            Q.Open;
            if Q.IsEmpty then
              Writeln('Oracle PCNFSAID: NAO ACHOU NUMTRANSVENDA ', Res.NumTransVenda)
            else
              Writeln(Format('Oracle PCNFSAID: ntv=%s nota=%d ped=%s total=%s cob=%s cx=%s fil=%s',
                [Q.FieldByName('NUMTRANSVENDA').AsString,
                 Q.FieldByName('NUMNOTA').AsInteger,
                 Q.FieldByName('NUMPED').AsString,
                 FormatFloat(',0.00', Q.FieldByName('VLTOTAL').AsCurrency),
                 Q.FieldByName('CODCOB').AsString,
                 Q.FieldByName('CAIXA').AsString,
                 Q.FieldByName('CODFILIAL').AsString]));

            Q.Close;
            Q.SQL.Text :=
              'SELECT COUNT(*) QTD FROM PCMOV WHERE NUMTRANSVENDA = :NTV';
            Q.ParamByName('NTV').AsLargeInt := Res.NumTransVenda;
            Q.Open;
            Writeln('Oracle PCMOV itens=', Q.FieldByName('QTD').AsInteger);

            Q.Close;
            Q.SQL.Text :=
              'SELECT COUNT(*) QTD FROM PCPREST WHERE NUMTRANSVENDA = :NTV';
            Q.ParamByName('NTV').AsLargeInt := Res.NumTransVenda;
            Q.Open;
            Writeln('Oracle PCPREST parcelas=', Q.FieldByName('QTD').AsInteger);

            Q.Close;
            Q.SQL.Text :=
              'SELECT QTVENDDIA FROM PCEST WHERE CODFILIAL = :F AND CODPROD = :P';
            Q.ParamByName('F').AsString := Contexto.Parametros.CodFilial;
            Q.ParamByName('P').AsInteger := Prod.CodProd;
            Q.Open;
            if not Q.IsEmpty then
              Writeln('Oracle PCEST.QTVENDDIA prod ', Prod.CodProd, '=',
                Q.FieldByName('QTVENDDIA').AsString);
          finally
            Q.Free;
          end;
        end;

        Writeln('--- Impressao DANFE (simulada) ---');
        Writeln('Impressora: ', Impressora);
        try
          if Res.NFCe.Autorizada and (Trim(Res.NFCe.XmlPath) <> '') then
          begin
            Writeln('NFC-e autorizada: imprimindo DANFE real do XML...');
            TFrmDanfe.ImprimirBobina(Config, Contexto, Venda, Res.NFCe);
          end
          else
          begin
            Writeln('NFC-e nao emitida (sem A1/CSC): imprimindo DANFE SIMULADO...');
            TFrmDanfe.ImprimirSimuladoBobina(Config, Contexto, Venda, Res.NumNota, Impressora);
          end;
          Writeln('DANFE: job enviado para a impressora.');
        except
          on E: Exception do
            Writeln('DANFE FALHOU: ', E.Message);
        end;

        if Res.EnviadaWinThor then
          Writeln('RESULTADO: OK — venda e faturamento chegaram no WinThor.')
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
      Writeln('ERRO: ', E.ClassName, ' — ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
