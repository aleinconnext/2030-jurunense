export type Filial = {
  codigo: string
  nome: string
  cidade: string
  uf: string
  caixas: number
}

export type Campo535 = {
  nome: string
  rotulo: string
  valor: string
  segredo: boolean
  preenchido: boolean
}

export type Grupo535 = {
  id: string
  titulo: string
  campos: Campo535[]
}

export type Config535 = {
  codigo: string
  nome: string
  somenteLeitura: boolean
  consultaSimples: boolean
  hubPronto: boolean
  certificadoPronto: boolean
  aviso: string
  pendencias: string[]
  grupos: Grupo535[]
}

export type CaixaLista = {
  numcx: number
  numcxfiscal: number
  codfilial: string
  nome: string
  liberado: boolean
  ativo: boolean
  serialVinculado: string
  posicao: string
  tipodocfiscal: string
  operador: string
}

export type CampoCaixa = {
  nome: string
  valor: string
  tipo: string
  tamanho: number
  editavel: boolean
}

export type CaixaDetalhe = CaixaLista & {
  filialNome: string
  campos: CampoCaixa[]
  svg: string
  texto: string
}

export type Sessao = {
  token: string
  matricula: number
  usuario: string
  nome: string
}

type ErroApi = { erro?: string }

export async function api<T>(
  metodo: string,
  caminho: string,
  token: string,
  corpo?: unknown,
): Promise<T> {
  const cabecalhos: Record<string, string> = { Accept: "application/json" }
  if (token) cabecalhos.Authorization = "Bearer " + token
  if (corpo !== undefined) {
    cabecalhos["Content-Type"] = "application/json; charset=utf-8"
  }
  const resp = await fetch(caminho, {
    method: metodo,
    headers: cabecalhos,
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  })
  const json = (await resp.json().catch(() => ({}))) as T & ErroApi
  if (!resp.ok) {
    throw new Error(json.erro || "HTTP " + resp.status)
  }
  return json
}

export function situacaoPos(caixa: { ativo: boolean; liberado: boolean }) {
  if (caixa.ativo) return "ativo"
  if (caixa.liberado) return "liberado"
  return "bloqueado"
}
