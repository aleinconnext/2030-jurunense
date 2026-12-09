unit uPDV.UI.Tema;

{ Identidade visual Jurunense aplicada sobre o layout do 2030 original (ver docs/REGRAS-UI.md).

  As telas (.dfm) são geradas a partir dos DFMs do 2030: mesmos componentes (ou o equivalente VCL padrão),
  mesmas posições, tamanhos, Anchors/Align, fontes, legendas e teclas. Esta unit concentra só o que é
  comum às telas: cores da marca, colunas das grades (antes TDBGrid) e o "zebrado" das grades. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Grids,
  Vcl.Menus, Vcl.ExtCtrls, Vcl.Imaging.pngimage, Vcl.Imaging.jpeg;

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

  { Desenha as grades como o 2030 (títulos, alinhamento por coluna e linhas zebradas - evento aoZebrarGrid). }
  TDesenhoGrade = class(TComponent)
  private
    FColunas: TColunasGrade;
    procedure DrawCell(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
  public
    class procedure Configurar(AGrade: TStringGrid; const AColunas: array of TColunaGrade);
  end;

function Coluna(const ACampo, ATitulo: string; ALargura: Integer;
  AAlinhamento: TAlignment = taLeftJustify): TColunaGrade;

{ Itens de menu herdados do 2030 que ainda não têm ação no PDV reduzido ficam desabilitados. }
procedure DesabilitarItensSemAcao(AMenu: TMenu);

{ O 2030 carregava o logo da loja de c:\winvarejo\compilados\Logo.bmp|jpg. Aqui: pasta do executável. }
procedure CarregarLogoLoja(AImagem: TImage);

{ Mensagem informativa do 2030 (MensagemInforma): caixa 'Informação' com o ícone de informação. }
procedure MensagemInforma(const AMsg: string);

implementation

uses
  Winapi.Windows, Vcl.Forms;

function Coluna(const ACampo, ATitulo: string; ALargura: Integer; AAlinhamento: TAlignment): TColunaGrade;
begin
  Result.Campo := ACampo;
  Result.Titulo := ATitulo;
  Result.Largura := ALargura;
  Result.Alinhamento := AAlinhamento;
end;

class procedure TDesenhoGrade.Configurar(AGrade: TStringGrid; const AColunas: array of TColunaGrade);
var
  D: TDesenhoGrade;
  I: Integer;
begin
  D := TDesenhoGrade.Create(AGrade);
  SetLength(D.FColunas, Length(AColunas));
  for I := 0 to High(AColunas) do
    D.FColunas[I] := AColunas[I];
  AGrade.ColCount := Length(AColunas);
  AGrade.FixedCols := 0;
  AGrade.FixedRows := 1;
  AGrade.DefaultDrawing := False;
  for I := 0 to High(AColunas) do
  begin
    AGrade.ColWidths[I] := AColunas[I].Largura;
    AGrade.Cells[I, 0] := AColunas[I].Titulo;
  end;
  AGrade.OnDrawCell := D.DrawCell;
end;

procedure TDesenhoGrade.DrawCell(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
var
  G: TStringGrid;
  Texto: string;
  X: Integer;
  Alinh: TAlignment;
begin
  G := Sender as TStringGrid;
  Texto := G.Cells[ACol, ARow];
  if ARow = 0 then
  begin
    G.Canvas.Brush.Color := G.FixedColor;
    G.Canvas.Font.Color := clWindowText;
    G.Canvas.Font.Style := [];
  end
  else if gdSelected in State then
  begin
    G.Canvas.Brush.Color := JURU_AZUL;
    G.Canvas.Font.Color := clWhite;
  end
  else
  begin
    if Odd(ARow) then
      G.Canvas.Brush.Color := G.Color
    else
      G.Canvas.Brush.Color := JURU_SUPERFICIE;
    G.Canvas.Font.Color := G.Font.Color;
  end;
  G.Canvas.FillRect(Rect);

  Alinh := taLeftJustify;
  if ACol <= High(FColunas) then
    Alinh := FColunas[ACol].Alinhamento;
  case Alinh of
    taRightJustify: X := Rect.Right - G.Canvas.TextWidth(Texto) - 3;
    taCenter: X := Rect.Left + (Rect.Width - G.Canvas.TextWidth(Texto)) div 2;
  else
    X := Rect.Left + 3;
  end;
  G.Canvas.TextRect(Rect, X, Rect.Top + (Rect.Height - G.Canvas.TextHeight(Texto)) div 2, Texto);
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
