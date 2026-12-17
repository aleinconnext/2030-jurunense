unit uPDV.Infra.VendorLib;

{ Localiza fbclient.dll / oci.dll 32-bit para o PDV (Win32).
  Ao copiar a pasta bin para outro PC, o VendorLib do .ini costuma apontar para um
  caminho absoluto da máquina de origem; o Oracle "instalado e funcionando" em
  Windows 64-bit quase sempre é o client 64-bit, que o PDV não carrega. }

interface

uses
  System.SysUtils;

{ True se o PE for IMAGE_FILE_MACHINE_I386 (Win32). }
function EhDllWin32(const AArquivo: string): Boolean;

{ Prefixo a pasta no PATH do processo (dependências do Instant Client / Firebird). }
procedure GarantirPastaNoPath(const APasta: string);

{ Resolve oci.dll 32-bit. APreferido = valor do .ini (pode estar vazio ou inválido). }
function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;

{ Resolve fbclient.dll 32-bit. }
function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;

implementation

uses
  Winapi.Windows, System.Classes;

const
  IMAGE_FILE_MACHINE_I386 = $014C;
  IMAGE_FILE_MACHINE_AMD64 = $8664;

function EhDllWin32(const AArquivo: string): Boolean;
var
  FS: TFileStream;
  DosMagic: Word;
  PeOffset: Integer;
  PeSig: Cardinal;
  Machine: Word;
begin
  Result := False;
  if (AArquivo = '') or (not FileExists(AArquivo)) then
    Exit;
  FS := TFileStream.Create(AArquivo, fmOpenRead or fmShareDenyNone);
  try
    if FS.Size < 64 then
      Exit;
    FS.ReadBuffer(DosMagic, SizeOf(DosMagic));
    if DosMagic <> $5A4D then
      Exit;
    FS.Position := $3C;
    FS.ReadBuffer(PeOffset, SizeOf(PeOffset));
    if (PeOffset <= 0) or (Int64(PeOffset) + 6 > FS.Size) then
      Exit;
    FS.Position := PeOffset;
    FS.ReadBuffer(PeSig, SizeOf(PeSig));
    if PeSig <> $00004550 then
      Exit;
    FS.ReadBuffer(Machine, SizeOf(Machine));
    Result := Machine = IMAGE_FILE_MACHINE_I386;
  finally
    FS.Free;
  end;
end;

function ArquiteturaDll(const AArquivo: string): string;
var
  FS: TFileStream;
  DosMagic: Word;
  PeOffset: Integer;
  PeSig: Cardinal;
  Machine: Word;
begin
  Result := 'desconhecida';
  if (AArquivo = '') or (not FileExists(AArquivo)) then
    Exit;
  FS := TFileStream.Create(AArquivo, fmOpenRead or fmShareDenyNone);
  try
    if FS.Size < 64 then
      Exit;
    FS.ReadBuffer(DosMagic, SizeOf(DosMagic));
    if DosMagic <> $5A4D then
      Exit;
    FS.Position := $3C;
    FS.ReadBuffer(PeOffset, SizeOf(PeOffset));
    if (PeOffset <= 0) or (Int64(PeOffset) + 6 > FS.Size) then
      Exit;
    FS.Position := PeOffset;
    FS.ReadBuffer(PeSig, SizeOf(PeSig));
    if PeSig <> $00004550 then
      Exit;
    FS.ReadBuffer(Machine, SizeOf(Machine));
    case Machine of
      IMAGE_FILE_MACHINE_I386: Result := '32-bit (Win32)';
      IMAGE_FILE_MACHINE_AMD64: Result := '64-bit (x64)';
    else
      Result := Format('0x%.4x', [Machine]);
    end;
  finally
    FS.Free;
  end;
end;

procedure GarantirPastaNoPath(const APasta: string);
var
  Pasta, PathAtual: string;
begin
  Pasta := ExcludeTrailingPathDelimiter(Trim(APasta));
  if (Pasta = '') or (not DirectoryExists(Pasta)) then
    Exit;
  PathAtual := GetEnvironmentVariable('PATH');
  if Pos(AnsiUpperCase(Pasta), AnsiUpperCase(PathAtual)) > 0 then
    Exit;
  SetEnvironmentVariable(PChar('PATH'), PChar(Pasta + PathSep + PathAtual));
end;

procedure AdicionarCandidato(Lista: TStrings; const ACaminho: string);
var
  C: string;
begin
  C := ExpandFileName(Trim(ACaminho));
  if (C = '') or (Lista.IndexOf(C) >= 0) then
    Exit;
  Lista.Add(C);
end;

procedure AdicionarGlobPasta(Lista: TStrings; const APai, AMascara, AArquivo: string);
var
  SR: TSearchRec;
  Base: string;
begin
  Base := IncludeTrailingPathDelimiter(APai);
  if not DirectoryExists(APai) then
    Exit;
  if FindFirst(Base + AMascara, faDirectory, SR) = 0 then
  try
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') and ((SR.Attr and faDirectory) <> 0) then
      begin
        AdicionarCandidato(Lista, Base + SR.Name + PathDelim + AArquivo);
        AdicionarCandidato(Lista, Base + SR.Name + PathDelim + 'bin' + PathDelim + AArquivo);
      end;
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
end;

procedure AdicionarDoPath(Lista: TStrings; const AArquivo: string);
var
  PathAtual, Parte: string;
  Partes: TArray<string>;
begin
  PathAtual := GetEnvironmentVariable('PATH');
  Partes := PathAtual.Split([PathSep]);
  for Parte in Partes do
    if Trim(Parte) <> '' then
      AdicionarCandidato(Lista, IncludeTrailingPathDelimiter(Trim(Parte)) + AArquivo);
end;

function EscolherDllWin32(Lista: TStrings; out ASo64: string): string;
var
  I: Integer;
  C: string;
begin
  Result := '';
  ASo64 := '';
  for I := 0 to Lista.Count - 1 do
  begin
    C := Lista[I];
    if not FileExists(C) then
      Continue;
    if EhDllWin32(C) then
      Exit(C);
    if ASo64 = '' then
      ASo64 := C + ' (' + ArquiteturaDll(C) + ')';
  end;
end;

function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;
var
  Cand: TStringList;
  PastaExe, OracleHome, So64: string;
begin
  AAviso := '';
  Cand := TStringList.Create;
  try
    Cand.CaseSensitive := False;
    if Trim(APreferido) <> '' then
      AdicionarCandidato(Cand, APreferido);

    PastaExe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    AdicionarCandidato(Cand, PastaExe + 'oci.dll');
    AdicionarCandidato(Cand, PastaExe + 'instantclient\oci.dll');
    AdicionarCandidato(Cand, PastaExe + 'oracle\oci.dll');

    OracleHome := Trim(GetEnvironmentVariable('ORACLE_HOME'));
    if OracleHome <> '' then
    begin
      AdicionarCandidato(Cand, IncludeTrailingPathDelimiter(OracleHome) + 'bin\oci.dll');
      AdicionarCandidato(Cand, IncludeTrailingPathDelimiter(OracleHome) + 'oci.dll');
    end;

    AdicionarDoPath(Cand, 'oci.dll');

    AdicionarGlobPasta(Cand, 'C:\', 'instantclient*', 'oci.dll');
    AdicionarGlobPasta(Cand, 'C:\oracle', '*', 'oci.dll');
    AdicionarGlobPasta(Cand, 'C:\app', '*', 'oci.dll');
    AdicionarGlobPasta(Cand, GetEnvironmentVariable('ProgramFiles(x86)'), 'Oracle*', 'oci.dll');
    AdicionarGlobPasta(Cand, GetEnvironmentVariable('ProgramFiles(x86)'), 'instantclient*', 'oci.dll');

    Result := EscolherDllWin32(Cand, So64);
    if Result <> '' then
    begin
      GarantirPastaNoPath(ExtractFilePath(Result));
      if (Trim(APreferido) <> '') and (not FileExists(APreferido)) then
        AAviso := Format(
          'VendorLib do .ini não existe (%s). Usando oci.dll 32-bit em %s.',
          [APreferido, Result])
      else if (Trim(APreferido) <> '') and FileExists(APreferido) and (not EhDllWin32(APreferido)) then
        AAviso := Format(
          'VendorLib do .ini é %s. O PDV é Win32; usando %s.',
          [ArquiteturaDll(APreferido), Result]);
      Exit;
    end;

    if So64 <> '' then
      AAviso :=
        'Encontrado Oracle Client apenas em 64-bit: ' + So64 + #13#10 +
        'O PDV2030.exe é Win32 e precisa do Instant Client Oracle 32-bit (oci.dll).'#13#10 +
        'Instale o Instant Client 32-bit (ex.: C:\instantclient_19_28) e aponte '#13#10 +
        '[Oracle] VendorLib=...\oci.dll no PDV2030.ini, ou copie a pasta para bin\instantclient\.'
    else
      AAviso :=
        'oci.dll 32-bit não encontrado. Instale o Instant Client Oracle 32-bit e configure '#13#10 +
        '[Oracle] VendorLib no PDV2030.ini (ou coloque em bin\instantclient\oci.dll).';
    Result := Trim(APreferido);
  finally
    Cand.Free;
  end;
end;

function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;
var
  Cand: TStringList;
  PastaExe, So64: string;
begin
  AAviso := '';
  Cand := TStringList.Create;
  try
    Cand.CaseSensitive := False;
    if Trim(APreferido) <> '' then
      AdicionarCandidato(Cand, APreferido);

    PastaExe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    AdicionarCandidato(Cand, PastaExe + 'fbclient.dll');
    AdicionarCandidato(Cand, PastaExe + 'firebird\fbclient.dll');

    AdicionarDoPath(Cand, 'fbclient.dll');

    AdicionarCandidato(Cand,
      'C:\Program Files (x86)\Firebird\Firebird_2_5\bin\fbclient.dll');
    AdicionarCandidato(Cand,
      'C:\Program Files\Firebird\Firebird_2_5\bin\fbclient.dll');
    AdicionarGlobPasta(Cand, 'C:\Program Files (x86)\Firebird', 'Firebird*', 'fbclient.dll');

    Result := EscolherDllWin32(Cand, So64);
    if Result <> '' then
    begin
      GarantirPastaNoPath(ExtractFilePath(Result));
      if (Trim(APreferido) <> '') and (not FileExists(APreferido)) then
        AAviso := Format(
          'VendorLib Firebird do .ini não existe (%s). Usando %s.',
          [APreferido, Result]);
      Exit;
    end;

    if So64 <> '' then
      AAviso := 'fbclient.dll encontrado só em 64-bit: ' + So64 +
        '. O PDV precisa do Firebird 2.5 client 32-bit.'
    else
      AAviso := 'fbclient.dll 32-bit não encontrado. Instale o Firebird 2.5 (x86) ou copie fbclient.dll para a pasta do .exe.';
    Result := Trim(APreferido);
  finally
    Cand.Free;
  end;
end;

end.
