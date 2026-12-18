unit uPDV.Infra.VendorLib;

{ VendorLib do PDV (Win32): DLLs na pasta do executável (ou subpasta instantclient).
  Deploy: copie Instant Client Oracle 32-bit completo + fbclient.dll + VC++ x86
  para a pasta do PDV2030.exe (tools/preparar-bin-deploy.ps1). }

interface

uses
  System.SysUtils;

function EhDllWin32(const AArquivo: string): Boolean;
function PastaDoExecutavel: string;
procedure PrepararPastaDlls(const APasta: string);
procedure PrepararPastaDllsDoExe;
function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;
function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;
procedure GarantirPastaNoPath(const APasta: string);

implementation

uses
  System.Classes, Winapi.Windows;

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

function PastaDoExecutavel: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

procedure GarantirPastaNoPath(const APasta: string);
var
  Pasta, PathAtual: string;
begin
  Pasta := ExcludeTrailingPathDelimiter(Trim(APasta));
  if (Pasta = '') or (not DirectoryExists(Pasta)) then
    Exit;
  PathAtual := GetEnvironmentVariable('PATH');
  SetEnvironmentVariable(PChar('PATH'), PChar(Pasta + PathSep + PathAtual));
end;

procedure PrepararPastaDlls(const APasta: string);
var
  Pasta: string;
begin
  Pasta := ExcludeTrailingPathDelimiter(Trim(APasta));
  if Pasta = '' then
    Pasta := ExcludeTrailingPathDelimiter(PastaDoExecutavel);
  GarantirPastaNoPath(Pasta);
  SetDllDirectory(PChar(Pasta));
end;

procedure PrepararPastaDllsDoExe;
begin
  PrepararPastaDlls(PastaDoExecutavel);
end;

function TemOraociei(const APasta: string): Boolean;
var
  SR: TSearchRec;
  Base: string;
begin
  Base := IncludeTrailingPathDelimiter(APasta);
  Result := FileExists(Base + 'oraociei19.dll') or FileExists(Base + 'oraociei.dll');
  if Result then
    Exit;
  if FindFirst(Base + 'oraociei*.dll', faAnyFile, SR) = 0 then
  try
    Result := True;
  finally
    System.SysUtils.FindClose(SR);
  end;
end;

function InstantClientOk(const APasta: string; out AOci, AMotivo: string): Boolean;
var
  Base: string;
begin
  Result := False;
  AOci := '';
  AMotivo := '';
  Base := IncludeTrailingPathDelimiter(APasta);
  if not DirectoryExists(APasta) then
  begin
    AMotivo := 'Pasta inexistente: ' + APasta;
    Exit;
  end;
  AOci := Base + 'oci.dll';
  if not FileExists(AOci) then
  begin
    AMotivo := 'Falta oci.dll em ' + Base;
    Exit;
  end;
  if not EhDllWin32(AOci) then
  begin
    AMotivo := Format('oci.dll em %s é %s (precisa Win32).', [Base, ArquiteturaDll(AOci)]);
    Exit;
  end;
  if not TemOraociei(Base) then
  begin
    AMotivo :=
      'Falta oraociei19.dll (biblioteca principal do Instant Client, ~190 MB) em:'#13#10 +
      Base + #13#10 +
      'Copiar só oci.dll não basta — copie o Instant Client 32-bit completo.';
    Exit;
  end;
  if not FileExists(Base + 'orannzsbb19.dll') and not FileExists(Base + 'orannzsbb.dll') then
  begin
    AMotivo := 'Falta orannzsbb19.dll em ' + Base;
    Exit;
  end;
  Result := True;
end;

function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;
var
  PastaExe, PastaIC, Oci, Motivo1, Motivo2: string;
begin
  AAviso := '';
  Result := '';
  PastaExe := PastaDoExecutavel;
  PastaIC := PastaExe + 'instantclient\';

  if InstantClientOk(PastaExe, Oci, Motivo1) then
  begin
    PrepararPastaDlls(PastaExe);
    Result := Oci;
    if (Trim(APreferido) <> '') and
       (not SameText(ExpandFileName(APreferido), ExpandFileName(Oci))) then
      AAviso := Format('Ignorando VendorLib do .ini (%s). Usando %s.', [APreferido, Oci]);
    Exit;
  end;

  if InstantClientOk(PastaIC, Oci, Motivo2) then
  begin
    PrepararPastaDlls(PastaIC);
    Result := Oci;
    AAviso := Format('Usando Instant Client em %s', [PastaIC]);
    Exit;
  end;

  { Fallback: aponta para oci na pasta do exe para a mensagem do FireDAC. }
  Result := PastaExe + 'oci.dll';
  PrepararPastaDlls(PastaExe);
  AAviso :=
    'Instant Client Oracle 32-bit incompleto na pasta do PDV.'#13#10#13#10 +
    'Pasta do .exe: ' + Motivo1 + #13#10;
  if DirectoryExists(PastaIC) then
    AAviso := AAviso + 'Subpasta instantclient: ' + Motivo2 + #13#10;
  AAviso := AAviso + #13#10 +
    'Copie a pasta bin completa (oci.dll + oraociei19.dll + VC++ x86) para o PC do caixa.';
end;

function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;
var
  Caminho: string;
begin
  AAviso := '';
  PrepararPastaDllsDoExe;
  Caminho := PastaDoExecutavel + 'fbclient.dll';
  Result := Caminho;

  if not FileExists(Caminho) then
  begin
    AAviso :=
      'fbclient.dll não encontrado na pasta do executável:'#13#10 + Caminho + #13#10 +
      'Copie o fbclient.dll 32-bit do Firebird 2.5 para a mesma pasta do PDV2030.exe.';
    Exit;
  end;

  if not EhDllWin32(Caminho) then
  begin
    AAviso := Format(
      'fbclient.dll na pasta do executável é %s. O PDV precisa da DLL 32-bit.',
      [ArquiteturaDll(Caminho)]);
    Exit;
  end;

  if (Trim(APreferido) <> '') and
     (not SameText(ExpandFileName(APreferido), ExpandFileName(Caminho))) then
    AAviso := Format(
      'Ignorando VendorLib Firebird do .ini (%s). Usando %s.',
      [APreferido, Caminho]);
end;

end.
