unit uPDV.UI.Tema;

{ Identidade visual Jurunense aplicada sobre o layout do 2030 original (ver docs/REGRAS-UI.md).

  As telas (.dfm) são geradas a partir dos DFMs do 2030: mesmos componentes (ou o equivalente VCL/Rx),
  mesmas posições, tamanhos, Anchors/Align, fontes, legendas e teclas. Esta unit concentra o que é
  comum às telas: cores da marca, grades RxLib (TRxDBGrid + TFDMemTable) e o zebrado Jurunense. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, Data.DB,
  Vcl.Graphics, Vcl.Controls, Vcl.Menus, Vcl.ExtCtrls, Vcl.Imaging.pngimage,
  Vcl.Imaging.jpeg, FireDAC.Comp.Client, FireDAC.Stan.Intf, RxDBCtrl;

const
  { Design system Jurunense (TColor = $00BBGGRR). }
  JURU_NAVY       = TColor($00521D13); // #131D52 texto, cabeçalhos, fundos escuros
  JURU_AZUL       = TColor($00C8320E); // #0E32C8 ação; substitui o clHotLight do fundo das telas do 2030
  JURU_CINZA      = TColor($00BDBDBD); // #BDBDBD bordas e desabilitados
  JURU_VERMELHO   = TColor($001F3BFE); // #FE3B1F destaque e alertas
  JURU_SUPERFICIE = TColor($00FAF6F5); // #F5F6FA fundo claro (linhas alternadas das grades)
  JURU_LINHA      = TColor($00EEE5E3); // #E3E5EE divisórias
  JURU_TEXTO2     = TColor($007A5F5A); // #5A5F7A texto secundário

type
  { Coluna de grade, copiada das Columns do TDBGrid original (FieldName, Title.Caption, Width, alinhamento). }
  TColunaGrade = record
    Campo: string;
    Titulo: string;
    Largura: Integer;
    Alinhamento: TAlignment;
  end;
  TColunasGrade = TArray<TColunaGrade>;

  { Liga um TRxDBGrid a um TFDMemTable em memória (preenchido pelo código, sem data-aware no banco).
    Zebrado via RowColorsUse da RxLib; seleção em azul Jurunense via OnGetCellParams. }
  TDesenhoGrade = class(TComponent)
  private
    FGrade: TRxDBGrid;
    FMem: TFDMemTable;
    FDs: TDataSource;
    FColunas: TColunasGrade;
    procedure GetCellParams(Sender: TObject; Field: TField; AFont: TFont;
      var Background: TColor; Highlight: Boolean);
  public
    class function Configurar(AGrade: TRxDBGrid; const AColunas: array of TColunaGrade): TFDMemTable;
    property Memoria: TFDMemTable read FMem;
  end;

function Coluna(const ACampo, ATitulo: string; ALargura: Integer;
  AAlinhamento: TAlignment = taLeftJustify): TColunaGrade;

{ Esvazia o MemTable ligado à grade (mantém estrutura e colunas). }
procedure LimparGrade(AGrade: TRxDBGrid);

{ Índice 0-based da linha atual do dataset da grade (-1 se vazio). }
function IndiceLinhaGrade(AGrade: TRxDBGrid): Integer;

{ Itens de menu herdados do 2030 que ainda não têm ação no PDV reduzido ficam desabilitados. }
procedure DesabilitarItensSemAcao(AMenu: TMenu);

{ O 2030 carregava o logo da loja de c:\winvarejo\compilados\Logo.bmp|jpg. Aqui: pasta do executável. }
procedure CarregarLogoLoja(AImagem: TImage);

{ Mensagem informativa do 2030 (MensagemInforma): caixa 'Informação' com o ícone de informação. }
procedure MensagemInforma(const AMsg: string);

implementation

uses
  Winapi.Windows, Vcl.Forms, Vcl.DBGrids;

function Coluna(const ACampo, ATitulo: string; ALargura: Integer; AAlinhamento: TAlignment): TColunaGrade;
begin
  Result.Campo := ACampo;
  Result.Titulo := ATitulo;
  Result.Largura := ALargura;
  Result.Alinhamento := AAlinhamento;
end;

class function TDesenhoGrade.Configurar(AGrade: TRxDBGrid;
  const AColunas: array of TColunaGrade): TFDMemTable;
var
  D: TDesenhoGrade;
  I: Integer;
  Col: TColumn;
  Fld: TFieldDef;
begin
  if AGrade = nil then
    raise EArgumentNilException.Create('AGrade');

  { Reaproveita se já configurada nesta grade. }
  if (AGrade.Tag <> 0) and (TObject(AGrade.Tag) is TDesenhoGrade) then
  begin
    D := TDesenhoGrade(AGrade.Tag);
    Result := D.FMem;
    Exit;
  end;

  D := TDesenhoGrade.Create(AGrade);
  AGrade.Tag := NativeInt(D);
  D.FGrade := AGrade;
  SetLength(D.FColunas, Length(AColunas));
  for I := 0 to High(AColunas) do
    D.FColunas[I] := AColunas[I];

  D.FMem := TFDMemTable.Create(D);
  D.FDs := TDataSource.Create(D);
  D.FDs.DataSet := D.FMem;

  D.FMem.FieldDefs.Clear;
  for I := 0 to High(AColunas) do
  begin
    Fld := D.FMem.FieldDefs.AddFieldDef;
    Fld.Name := AColunas[I].Campo;
    Fld.DataType := ftWideString;
    Fld.Size := 512;
  end;
  D.FMem.CreateDataSet;
  D.FMem.LogChanges := False;

  AGrade.DataSource := D.FDs;
  AGrade.ReadOnly := True;
  AGrade.Options := AGrade.Options + [dgRowSelect] - [dgEditing, dgConfirmDelete];
  AGrade.RowColorsUse := True;
  AGrade.RowColor1 := clWindow;
  AGrade.RowColor2 := JURU_SUPERFICIE;
  AGrade.OnGetCellParams := D.GetCellParams;

  AGrade.Columns.BeginUpdate;
  try
    AGrade.Columns.Clear;
    for I := 0 to High(AColunas) do
    begin
      Col := AGrade.Columns.Add;
      Col.FieldName := AColunas[I].Campo;
      Col.Title.Caption := AColunas[I].Titulo;
      Col.Width := AColunas[I].Largura;
      Col.Alignment := AColunas[I].Alinhamento;
      Col.Title.Alignment := AColunas[I].Alinhamento;
      Col.ReadOnly := True;
    end;
  finally
    AGrade.Columns.EndUpdate;
  end;

  Result := D.FMem;
end;

procedure TDesenhoGrade.GetCellParams(Sender: TObject; Field: TField; AFont: TFont;
  var Background: TColor; Highlight: Boolean);
begin
  if Highlight then
  begin
    Background := JURU_AZUL;
    AFont.Color := clWhite;
  end;
end;

procedure LimparGrade(AGrade: TRxDBGrid);
var
  Ds: TDataSet;
begin
  if (AGrade = nil) or (AGrade.DataSource = nil) or (AGrade.DataSource.DataSet = nil) then
    Exit;
  Ds := AGrade.DataSource.DataSet;
  Ds.DisableControls;
  try
    Ds.Close;
    Ds.Open;
  finally
    Ds.EnableControls;
  end;
end;

function IndiceLinhaGrade(AGrade: TRxDBGrid): Integer;
var
  Ds: TDataSet;
begin
  Result := -1;
  if (AGrade = nil) or (AGrade.DataSource = nil) or (AGrade.DataSource.DataSet = nil) then
    Exit;
  Ds := AGrade.DataSource.DataSet;
  if not Ds.Active or Ds.IsEmpty then
    Exit;
  Result := Ds.RecNo - 1;
end;

procedure DesabilitarItensSemAcao(AMenu: TMenu);

  procedure Percorrer(AItem: TMenuItem);
  var
    I: Integer;
  begin
    for I := 0 to AItem.Count - 1 do
    begin
      if AItem[I].Count > 0 then
        Percorrer(AItem[I])
      else if (AItem[I].Caption <> '-') and not Assigned(AItem[I].OnClick) then
        AItem[I].Enabled := False;
    end;
  end;

begin
  Percorrer(AMenu.Items);
end;

procedure CarregarLogoLoja(AImagem: TImage);
const
  ARQUIVOS: array[0..2] of string = ('Logo.png', 'Logo.jpg', 'Logo.bmp');
var
  Pasta: string;
  I: Integer;
begin
  Pasta := ExtractFilePath(Application.ExeName);
  for I := Low(ARQUIVOS) to High(ARQUIVOS) do
    if FileExists(Pasta + ARQUIVOS[I]) then
    begin
      AImagem.Picture.LoadFromFile(Pasta + ARQUIVOS[I]);
      Exit;
    end;
  { Sem arquivo: fica o logo Jurunense embutido no .dfm. }
end;

procedure MensagemInforma(const AMsg: string);
begin
  Application.MessageBox(PChar(AMsg), 'Informação', MB_ICONINFORMATION);
end;

end.
