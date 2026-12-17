unit uPDV.Infra.VendorLib;

{ VendorLib do PDV (Win32): sempre na mesma pasta do executável.
  Copie o Instant Client Oracle 32-bit (oci.dll + dependências) e o fbclient.dll
  32-bit do Firebird 2.5 para a pasta do PDV2030.exe. Assim a pasta bin é portável. }

interface

uses
  System.SysUtils;

{ True se o PE for IMAGE_FILE_MACHINE_I386 (Win32). }
function EhDllWin32(const AArquivo: string): Boolean;

{ Pasta do .exe (com barra final). }
function PastaDoExecutavel: string;

{ Garante que a pasta do .exe é a 1ª no PATH e no SetDllDirectory (dependências). }
procedure PrepararPastaDllsDoExe;

{ Resolve oci.dll na pasta do .exe (ignora caminhos absolutos de outra máquina). }
function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;

{ Resolve fbclient.dll na pasta do .exe. }
function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;

{ Compat: prefixa pasta no PATH do processo. }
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
  if Pos(AnsiUpperCase(Pasta + PathSep), AnsiUpperCase(PathAtual + PathSep)) = 1 then
    Exit;
  if Pos(AnsiUpperCase(Pasta), AnsiUpperCase(PathAtual)) > 0 then
  begin
    { Já está no PATH, mas garante prioridade no início. }
  end;
  SetEnvironmentVariable(PChar('PATH'), PChar(Pasta + PathSep + PathAtual));
end;

procedure PrepararPastaDllsDoExe;
var
  Pasta: string;
begin
  Pasta := ExcludeTrailingPathDelimiter(PastaDoExecutavel);
  GarantirPastaNoPath(Pasta);
  { Dependências do oci.dll/fbclient.dll carregam da pasta do .exe. }
  SetDllDirectory(PChar(Pasta));
end;

function DllNaPastaDoExe(const ANomeArquivo: string): string;
begin
  Result := PastaDoExecutavel + ANomeArquivo;
end;

function ResolverDllNaPastaDoExe(const ANomeArquivo, ARotulo: string;
  const APreferido: string; out AAviso: string): string;
var
  Caminho: string;
begin
  AAviso := '';
  PrepararPastaDllsDoExe;
  Caminho := DllNaPastaDoExe(ANomeArquivo);
  Result := Caminho;

  if not FileExists(Caminho) then
  begin
    AAviso := Format(
      '%s não encontrado na pasta do executável:'#13#10'%s'#13#10#13#10 +
      'Copie o %s 32-bit (e dependências) para a mesma pasta do PDV2030.exe.',
      [ANomeArquivo, Caminho, ARotulo]);
    Exit;
  end;

  if not EhDllWin32(Caminho) then
  begin
    AAviso := Format(
      '%s na pasta do executável é %s.'#13#10 +
      'O PDV2030.exe é Win32 e precisa da DLL 32-bit na mesma pasta.',
      [ANomeArquivo, ArquiteturaDll(Caminho)]);
    Exit;
  end;

  if (Trim(APreferido) <> '') and
     (not SameText(ExpandFileName(APreferido), ExpandFileName(Caminho))) then
    AAviso := Format(
      'Ignorando VendorLib do .ini (%s). Usando %s na pasta do executável.',
      [APreferido, Caminho]);
end;

function ResolverOracleVendorLib(const APreferido: string; out AAviso: string): string;
begin
  Result := ResolverDllNaPastaDoExe('oci.dll', 'Instant Client Oracle', APreferido, AAviso);
end;

function ResolverFirebirdVendorLib(const APreferido: string; out AAviso: string): string;
begin
  Result := ResolverDllNaPastaDoExe('fbclient.dll', 'cliente Firebird 2.5', APreferido, AAviso);
end;

end.
