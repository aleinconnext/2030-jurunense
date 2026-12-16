program TesteHomologF5VA;

{ Harness de reteste: espelho PCFILIAL→PARAMETRO, PCESTCRCOMPENSACAO e consultas VA (RI/lote).
  Uso (pasta bin): TesteHomologF5VA.exe
  Autorizado pelo usuário em 15/12/2026 (passos 1 e 2: merge + reteste homologação). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  uPDV.Tipos in 'dominio\uPDV.Tipos.pas',
  uPDV.Config in 'infra\uPDV.Config.pas',
  uPDV.Conexoes in 'infra\uPDV.Conexoes.pas',
  uPDV.Repo.Parametros in 'repositorios\uPDV.Repo.Parametros.pas',
  uPDV.Repo.PedidoVA in 'repositorios\uPDV.Repo.PedidoVA.pas',
  uPDV.Repo.Exportacao in 'repositorios\uPDV.Repo.Exportacao.pas',
  uPDV.Repo.VendaAssistida in 'repositorios\uPDV.Repo.VendaAssistida.pas';

var
  Config: TPDVConfig;
  Conexoes: TConexoes;
  RepoParam: TRepoParametros;
  RepoPed: TRepoPedidoVA;
  Exp: TRepoExportacao;
  Antes, Depois: TParametrosPDV;
  Q: TFDQuery;
  Pedidos: TPedidosVAResumo;
  Filtro: TFiltroPedidosVA;
  I, AchouRI, AchouLote: Integer;
  ItensRI: TArray<TItemRI>;
  OkFilial, OkHub, OkCert: Boolean;
  MsgExp: string;
  CodBanco: Integer;
begin
  try
    Writeln('=== TesteHomologF5VA 15/12/2026 ===');
    { Usa o mesmo PDV2030.ini do caixa (nao cria .ini proprio com credenciais). }
    Config := TPDVConfig.Create(ExtractFilePath(ParamStr(0)) + 'PDV2030.ini');
    Config.Carregar;
    Conexoes := TConexoes.Create(Config);
    try
      Conexoes.ConectarLocal;
      Writeln('Firebird: OK');
      try
        Conexoes.ConectarWinThor;
        Writeln('Oracle WinThor: OK');
      except
        on E: Exception do
        begin
          Writeln('Oracle: FALHOU - ', E.Message);
          Halt(1);
        end;
      end;

      RepoParam := TRepoParametros.Create(Conexoes);
      try
        Antes := RepoParam.Carregar;
        Writeln(Format('PARAMETRO antes: filial=%s emp=%s UF=%s VALIDARRI=%s USAVA=%s CONS=%d',
          [Antes.CodFilial, Antes.Empresa, Antes.Estado,
           BoolToStr(Antes.ValidarRI, True), BoolToStr(Antes.UsaVendaAssistida, True),
           Antes.ConsumidorFinal]));

        OkHub := RepoParam.AtualizarHubDoWinThor(Antes.CodFilial);
        OkFilial := RepoParam.AtualizarFilialDoWinThor(Antes.CodFilial);
        OkCert := RepoParam.AtualizarCertificadoDoWinThor(Antes.CodFilial);
        Depois := RepoParam.Carregar;
        Writeln(Format('Espelho Hub=%s Filial=%s Cert=%s; Cert535Pronto=%s (%d bytes A1)',
          [BoolToStr(OkHub, True), BoolToStr(OkFilial, True), BoolToStr(OkCert, True),
           BoolToStr(Depois.Certificado535Pronto, True), Length(Depois.CertificadoA1)]));
        Writeln(Format('PARAMETRO depois: emp=%s UF=%s CNPJ=%s VALIDARRI=%s USAVA=%s CONS=%d IBGE=%d',
          [Depois.Empresa, Depois.Estado, Depois.CpfCnpj,
           BoolToStr(Depois.ValidarRI, True), BoolToStr(Depois.UsaVendaAssistida, True),
           Depois.ConsumidorFinal, Depois.CodIbgeCidade]));
        if Depois.ConsumidorFinal <= 0 then
          Writeln('AVISO: CONSUMIDORFINAL ficou <= 0 apos espelho');
        if not Depois.Certificado535Pronto then
          Writeln('AVISO: Certificado A1/CSC ausente na rotina 535 (PCFILIAL) — NFC-e nao emitira na SEFAZ');
      finally
        RepoParam.Free;
      end;

      { PCESTCRCOMPENSACAO: estrutura + saldo do banco do caixa. }
      Q := Conexoes.NovaQueryLocal;
      try
        Q.SQL.Text := 'SELECT CODBANCO FROM PARAMETRO';
        Q.Open;
        CodBanco := Q.Fields[0].AsInteger;
        Q.Close;
      finally
        Q.Free;
      end;
      Q := Conexoes.NovaQueryWinThor;
      try
        Q.SQL.Text :=
          'SELECT COUNT(*) QT FROM USER_TABLES WHERE TABLE_NAME = ''PCESTCRCOMPENSACAO''';
        Q.Open;
        Writeln(Format('Oracle PCESTCRCOMPENSACAO existe=%s',
          [BoolToStr(Q.Fields[0].AsInteger > 0, True)]));
        Q.Close;
        Q.SQL.Text :=
          'SELECT MES, ANO, CODBANCO, CODMOEDA, NVL(VALORDEBITO,0) VD, NVL(VALORCREDITO,0) VC, ' +
          '       NVL(SALDO,0) SALDO FROM PCESTCRCOMPENSACAO ' +
          ' WHERE CODBANCO = :B AND CODMOEDA = ''00'' ' +
          '   AND MES = TO_CHAR(SYSDATE, ''MM'') AND ANO = TO_CHAR(SYSDATE, ''YYYY'')';
        Q.ParamByName('B').AsInteger := CodBanco;
        Q.Open;
        if Q.IsEmpty then
          Writeln(Format('Compensacao mes atual banco %d: (sem linha ainda)', [CodBanco]))
        else
          Writeln(Format('Compensacao mes atual banco %d: deb=%.2f cred=%.2f saldo=%.2f',
            [CodBanco, Q.FieldByName('VD').AsFloat, Q.FieldByName('VC').AsFloat,
             Q.FieldByName('SALDO').AsFloat]));
        Q.Close;
      finally
        Q.Free;
      end;

      { Exportacao F5 (exercita compensacao se houver sangria/suprimento pendente). }
      Exp := TRepoExportacao.Create(Conexoes, Depois);
      try
        MsgExp := Exp.ExportarCaixa;
        if Trim(MsgExp) = '' then
          Writeln('ExportarCaixa: OK (sem erros)')
        else
          Writeln('ExportarCaixa erros:'#13#10, MsgExp);
      finally
        Exp.Free;
      end;

      { VA: pedidos pendentes + RI/lote. }
      RepoPed := TRepoPedidoVA.Create(Conexoes);
      try
        with TRepoVendaAssistida.Create(Conexoes) do
        try
          Filtro := Default(TFiltroPedidosVA);
          Filtro.DataIni := Date - 30;
          Filtro.DataFim := Date;
          Pedidos := ListarPendentes(Depois.CodFilial, Filtro);
        finally
          Free;
        end;
        Writeln(Format('Pedidos VA pendentes (30d): %d', [Length(Pedidos)]));
        AchouRI := 0;
        AchouLote := 0;
        for I := 0 to High(Pedidos) do
        begin
          if RepoPed.TemItemRI(Pedidos[I].NumPed) then
          begin
            Inc(AchouRI);
            if AchouRI <= 3 then
            begin
              ItensRI := RepoPed.ItensRIaConferir(Pedidos[I].NumPed);
              Writeln(Format('  RI pedido %d: %d item(ns) a conferir',
                [Pedidos[I].NumPed, Length(ItensRI)]));
            end;
          end;
          if RepoPed.TemProdutoComLote(Pedidos[I].NumPed) then
          begin
            Inc(AchouLote);
            if AchouLote <= 3 then
              Writeln(Format('  LOTE pedido %d: TemProdutoComLote=True', [Pedidos[I].NumPed]));
          end;
        end;
        Writeln(Format('Resumo VA: com RI=%d com lote=%d', [AchouRI, AchouLote]));
        if AchouRI = 0 then
          Writeln('AVISO: nenhum pedido pendente com RI para exercitar a tela V');
        if AchouLote = 0 then
          Writeln('AVISO: nenhum pedido pendente com lote para exercitar a tela T');
      finally
        RepoPed.Free;
      end;

      Writeln('=== FIM OK ===');
    finally
      Conexoes.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('ERRO: ', E.ClassName, ' - ', E.Message);
      Halt(2);
    end;
  end;
end.
