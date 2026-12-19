import { useMemo, useState } from "react"
import { Search } from "lucide-react"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import {
  ABAS_CAIXA,
  abaDoCampo,
  campoLargo,
  rotuloCampo,
} from "@/lib/camposCaixa"
import type { CampoCaixa } from "@/lib/api"

type Props = {
  campos: CampoCaixa[]
  valores: Record<string, string>
  onChange: (nome: string, valor: string) => void
}

function texto(valor: string) {
  return valor.toLowerCase()
}

function combina(campo: CampoCaixa, valor: string, pesquisa: string) {
  if (!pesquisa) return true
  const blob = texto(campo.nome + " " + rotuloCampo(campo.nome) + " " + valor)
  return blob.includes(pesquisa)
}

function Campo({
  campo,
  valor,
  onChange,
}: {
  campo: CampoCaixa
  valor: string
  onChange: (nome: string, valor: string) => void
}) {
  return (
    <div className={"grid gap-1.5 " + (campoLargo(campo.nome) ? "sm:col-span-2 xl:col-span-3" : "")}>
      <div className="flex items-baseline justify-between gap-2">
        <Label htmlFor={"campo-" + campo.nome}>{rotuloCampo(campo.nome)}</Label>
        <span className="truncate text-[11px] tracking-wide text-muted-foreground">{campo.nome}</span>
      </div>
      <Input
        id={"campo-" + campo.nome}
        value={valor}
        readOnly={!campo.editavel}
        inputMode={campo.tipo === "numero" ? "decimal" : undefined}
        maxLength={campo.tamanho > 0 && campo.tipo === "texto" ? campo.tamanho : undefined}
        className={!campo.editavel ? "bg-muted" : undefined}
        onChange={(e) => onChange(campo.nome, e.target.value)}
      />
    </div>
  )
}

export function FormCaixa({ campos, valores, onChange }: Props) {
  const [aba, setAba] = useState(ABAS_CAIXA[0].id)
  const [pesquisa, setPesquisa] = useState("")
  const q = texto(pesquisa.trim())

  const porNome = useMemo(() => {
    const mapa = new Map<string, CampoCaixa>()
    for (const campo of campos) mapa.set(campo.nome, campo)
    return mapa
  }, [campos])

  const outros = useMemo(
    () => campos.filter((campo) => abaDoCampo(campo.nome) === "outros"),
    [campos],
  )

  const abas = useMemo(() => {
    const lista = ABAS_CAIXA.map((item) => ({
      ...item,
      camposVisiveis: item.campos
        .map((nome) => porNome.get(nome))
        .filter((campo): campo is CampoCaixa => Boolean(campo)),
    }))
    if (outros.length) {
      lista.push({ id: "outros", titulo: "Outros", campos: outros.map((c) => c.nome), camposVisiveis: outros })
    }
    return lista
  }, [porNome, outros])

  const resultados = useMemo(() => {
    if (!q) return []
    return campos.filter((campo) => combina(campo, valores[campo.nome] || "", q))
  }, [campos, valores, q])

  function grade(lista: CampoCaixa[]) {
    if (!lista.length) {
      return <p className="text-sm text-muted-foreground">Nenhum campo neste grupo.</p>
    }
    return (
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {lista.map((campo) => (
          <Campo
            key={campo.nome}
            campo={campo}
            valor={valores[campo.nome] || ""}
            onChange={onChange}
          />
        ))}
      </div>
    )
  }

  return (
    <div className="grid gap-4">
      <div className="relative max-w-md">
        <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
        <Input
          className="pl-8"
          placeholder="Pesquisar campo, nome ou valor"
          value={pesquisa}
          onChange={(e) => setPesquisa(e.target.value)}
        />
      </div>

      {q ? (
        <section className="rounded-xl bg-card p-4 ring-1 ring-foreground/10">
          <h2 className="mb-4 text-sm font-medium">
            {resultados.length === 1
              ? "1 campo encontrado"
              : resultados.length
                ? resultados.length + " campos encontrados"
                : "Nenhum campo com essa pesquisa."}
          </h2>
          {resultados.length ? grade(resultados) : null}
        </section>
      ) : (
        <Tabs value={aba} onValueChange={setAba} className="gap-4">
          <TabsList className="h-auto w-full max-w-full justify-start overflow-x-auto overflow-y-hidden">
            {abas.map((item) => (
              <TabsTrigger key={item.id} value={item.id} className="flex-none px-3">
                {item.titulo}
                <span className="text-xs text-muted-foreground">{item.camposVisiveis.length}</span>
              </TabsTrigger>
            ))}
          </TabsList>
          {abas.map((item) => (
            <TabsContent key={item.id} value={item.id}>
              <section className="rounded-xl bg-card p-4 ring-1 ring-foreground/10">
                {grade(item.camposVisiveis)}
              </section>
            </TabsContent>
          ))}
        </Tabs>
      )}
    </div>
  )
}
