import { CreditCard, IdCard, Receipt, type LucideIcon } from "lucide-react"
import { Alert, AlertDescription } from "@/components/ui/alert"
import { Badge } from "@/components/ui/badge"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import type { Campo535, Config535 } from "@/lib/api"

const ICONE: Record<string, LucideIcon> = {
  emitente: IdCard,
  nfce: Receipt,
  hub: CreditCard,
}

function textoCampo(campo: Campo535) {
  if (campo.segredo) return campo.preenchido ? "Preenchido" : "Não informado"
  const valor = (campo.valor || "").trim()
  if (!valor) return "—"
  if (valor === "S") return "Sim"
  if (valor === "N") return "Não"
  return valor
}

export function PainelConfig535({ dados }: { dados: Config535 }) {
  const grupos = dados.grupos || []
  const primeira = grupos[0]?.id || "emitente"

  return (
    <div className="grid gap-4">
      <div className="flex flex-wrap gap-2">
        <Badge variant={dados.hubPronto ? "default" : "destructive"}>
          {dados.hubPronto ? "Payment Hub pronto" : "Payment Hub incompleto"}
        </Badge>
        <Badge variant={dados.certificadoPronto ? "default" : "destructive"}>
          {dados.certificadoPronto ? "Certificado e CSC prontos" : "Certificado ou CSC incompleto"}
        </Badge>
        <Badge variant="outline">Somente leitura</Badge>
      </div>

      {dados.aviso ? (
        <Alert>
          <AlertDescription>{dados.aviso}</AlertDescription>
        </Alert>
      ) : null}

      {(dados.pendencias || []).length ? (
        <Alert variant="destructive">
          <AlertDescription>
            <ul className="grid list-disc gap-1 pl-4">
              {dados.pendencias.map((item) => (
                <li key={item}>{item}</li>
              ))}
            </ul>
          </AlertDescription>
        </Alert>
      ) : null}

      <Tabs defaultValue={primeira} className="gap-4">
        <TabsList className="h-auto w-full max-w-full justify-start overflow-x-auto overflow-y-hidden">
          {grupos.map((grupo) => {
            const Icone = ICONE[grupo.id] || IdCard
            return (
              <TabsTrigger key={grupo.id} value={grupo.id} className="flex-none px-3">
                <Icone data-icon="inline-start" aria-hidden="true" />
                {grupo.titulo}
              </TabsTrigger>
            )
          })}
        </TabsList>
        {grupos.map((grupo) => (
          <TabsContent key={grupo.id} value={grupo.id}>
            <section className="rounded-xl bg-card p-4 ring-1 ring-foreground/10">
              <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
                {(grupo.campos || []).map((campo) => (
                  <div key={campo.nome} className="grid gap-1">
                    <div className="flex items-baseline justify-between gap-2">
                      <span className="text-sm font-medium">{campo.rotulo}</span>
                      <span className="truncate text-[11px] tracking-wide text-muted-foreground">{campo.nome}</span>
                    </div>
                    <p className="break-all text-sm">{textoCampo(campo)}</p>
                  </div>
                ))}
              </div>
            </section>
          </TabsContent>
        ))}
      </Tabs>
    </div>
  )
}
