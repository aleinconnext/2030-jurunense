import { useEffect, useMemo, useState, type FormEvent } from "react"
import {
  ArrowLeft,
  Building2,
  Lock,
  LockOpen,
  LogIn,
  LogOut,
  MonitorSmartphone,
  Pencil,
  Printer,
  QrCode,
  Save,
  Search,
  Server,
  Store,
  Unlink,
  User,
} from "lucide-react"
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog"
import { Alert, AlertDescription } from "@/components/ui/alert"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select"
import { Skeleton } from "@/components/ui/skeleton"
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table"
import {
  api,
  situacaoPos,
  type CaixaDetalhe,
  type CaixaLista,
  type Filial,
  type Sessao,
} from "@/lib/api"

type Vista = "login" | "filiais" | "caixas" | "caixa"

function texto(valor: string) {
  return valor.toLowerCase()
}

function BadgePos({ caixa }: { caixa: { ativo: boolean; liberado: boolean } }) {
  const sit = situacaoPos(caixa)
  if (sit === "ativo") return <Badge>Ativo</Badge>
  if (sit === "liberado") return <Badge variant="secondary">Liberado</Badge>
  return <Badge variant="destructive">Bloqueado</Badge>
}

export default function App() {
  const [token, setToken] = useState(() => sessionStorage.getItem("setupTok") || "")
  const [nomeSessao, setNomeSessao] = useState(() => sessionStorage.getItem("setupNome") || "")
  const [filial, setFilial] = useState(() => sessionStorage.getItem("setupFilial") || "")
  const [urlPublica, setUrlPublica] = useState("")
  const [vista, setVista] = useState<Vista>(token ? "filiais" : "login")
  const [usuario, setUsuario] = useState("")
  const [senha, setSenha] = useState("")
  const [loginErro, setLoginErro] = useState("")
  const [entrando, setEntrando] = useState(false)
  const [filiais, setFiliais] = useState<Filial[]>([])
  const [pesqFilial, setPesqFilial] = useState("")
  const [filtroFilial, setFiltroFilial] = useState("todas")
  const [filialErro, setFilialErro] = useState("")
  const [carregandoFiliais, setCarregandoFiliais] = useState(false)
  const [caixas, setCaixas] = useState<CaixaLista[]>([])
  const [pesqCaixa, setPesqCaixa] = useState("")
  const [filtroPos, setFiltroPos] = useState("todos")
  const [filtroDoc, setFiltroDoc] = useState("todos")
  const [filtroPosicao, setFiltroPosicao] = useState("todas")
  const [listaErro, setListaErro] = useState("")
  const [carregandoCaixas, setCarregandoCaixas] = useState(false)
  const [detalhe, setDetalhe] = useState<CaixaDetalhe | null>(null)
  const [valores, setValores] = useState<Record<string, string>>({})
  const [pesqCampo, setPesqCampo] = useState("")
  const [detErro, setDetErro] = useState("")
  const [detOk, setDetOk] = useState("")
  const [salvando, setSalvando] = useState(false)
  const [qrAberto, setQrAberto] = useState(false)
  const [qrCaixa, setQrCaixa] = useState<CaixaDetalhe | null>(null)
  const [confirmarDesvincular, setConfirmarDesvincular] = useState(false)

  const filialAtual = filiais.find((f) => String(f.codigo) === String(filial))

  const filiaisFiltradas = useMemo(() => {
    const q = texto(pesqFilial)
    return filiais.filter((f) => {
      const blob = texto([f.codigo, f.nome, f.cidade, f.uf].join(" "))
      if (q && !blob.includes(q)) return false
      if (filtroFilial === "com" && !(f.caixas > 0)) return false
      if (filtroFilial === "sem" && f.caixas > 0) return false
      return true
    })
  }, [filiais, pesqFilial, filtroFilial])

  const docs = useMemo(
    () => [...new Set(caixas.map((c) => c.tipodocfiscal).filter(Boolean))],
    [caixas],
  )
  const posicoes = useMemo(
    () => [...new Set(caixas.map((c) => c.posicao).filter(Boolean))],
    [caixas],
  )

  const caixasFiltrados = useMemo(() => {
    const q = texto(pesqCaixa)
    return caixas.filter((c) => {
      const blob = texto(
        [c.numcx, c.nome, c.numcxfiscal, c.operador, c.serialVinculado, c.tipodocfiscal, c.posicao].join(" "),
      )
      if (q && !blob.includes(q)) return false
      if (filtroPos !== "todos" && situacaoPos(c) !== filtroPos) return false
      if (filtroDoc !== "todos" && c.tipodocfiscal !== filtroDoc) return false
      if (filtroPosicao !== "todas" && c.posicao !== filtroPosicao) return false
      return true
    })
  }, [caixas, pesqCaixa, filtroPos, filtroDoc, filtroPosicao])

  const camposVisiveis = useMemo(() => {
    if (!detalhe) return []
    const q = texto(pesqCampo)
    return detalhe.campos.filter((campo) => {
      const blob = texto(campo.nome + " " + (valores[campo.nome] || ""))
      return !q || blob.includes(q)
    })
  }, [detalhe, pesqCampo, valores])

  function sair() {
    setToken("")
    setNomeSessao("")
    setFilial("")
    setDetalhe(null)
    sessionStorage.removeItem("setupTok")
    sessionStorage.removeItem("setupNome")
    sessionStorage.removeItem("setupFilial")
    setVista("login")
  }

  async function carregarFiliais(tok = token) {
    setCarregandoFiliais(true)
    setFilialErro("")
    try {
      const dados = await api<{ filiais: Filial[] }>("GET", "/setup/filiais", tok)
      setFiliais(dados.filiais || [])
      const salva = sessionStorage.getItem("setupFilial") || ""
      if (salva && (dados.filiais || []).some((f) => String(f.codigo) === salva)) {
        await escolherFilial(salva, tok)
      } else {
        setVista("filiais")
      }
    } catch (e) {
      const msg = e instanceof Error ? e.message : String(e)
      if (msg.toLowerCase().includes("login") || msg.includes("401")) {
        sair()
        return
      }
      setFilialErro(msg)
      setVista("filiais")
    } finally {
      setCarregandoFiliais(false)
    }
  }

  async function escolherFilial(cod: string, tok = token) {
    setFilial(cod)
    sessionStorage.setItem("setupFilial", cod)
    setVista("caixas")
    setCarregandoCaixas(true)
    setListaErro("")
    try {
      const dados = await api<{ caixas: CaixaLista[]; urlPublica: string }>(
        "GET",
        "/setup/caixas?filial=" + encodeURIComponent(cod),
        tok,
      )
      setCaixas(dados.caixas || [])
      if (dados.urlPublica) setUrlPublica(dados.urlPublica)
    } catch (e) {
      setListaErro(e instanceof Error ? e.message : String(e))
    } finally {
      setCarregandoCaixas(false)
    }
  }

  async function abrirCaixa(numcx: number) {
    setDetErro("")
    setDetOk("")
    setPesqCampo("")
    try {
      const dados = await api<CaixaDetalhe>("GET", "/setup/caixa/" + numcx, token)
      setDetalhe(dados)
      const mapa: Record<string, string> = {}
      for (const campo of dados.campos || []) mapa[campo.nome] = campo.valor || ""
      setValores(mapa)
      setVista("caixa")
    } catch (e) {
      setListaErro(e instanceof Error ? e.message : String(e))
    }
  }

  async function mostrarQr(numcx: number) {
    try {
      const dados = await api<CaixaDetalhe>("GET", "/setup/caixa/" + numcx, token)
      setQrCaixa(dados)
      setQrAberto(true)
    } catch (e) {
      const msg = e instanceof Error ? e.message : String(e)
      if (vista === "caixa") setDetErro(msg)
      else setListaErro(msg)
    }
  }

  async function entrar(ev: FormEvent) {
    ev.preventDefault()
    setLoginErro("")
    setEntrando(true)
    try {
      const sessao = await api<Sessao>("POST", "/setup/login", "", {
        usuario: usuario.trim(),
        senha,
      })
      const nome = (sessao.nome || sessao.usuario) + " - mat. " + sessao.matricula
      setToken(sessao.token)
      setNomeSessao(nome)
      sessionStorage.setItem("setupTok", sessao.token)
      sessionStorage.setItem("setupNome", nome)
      await carregarFiliais(sessao.token)
    } catch (e) {
      setLoginErro(e instanceof Error ? e.message : String(e))
    } finally {
      setEntrando(false)
    }
  }

  async function salvarCaixa() {
    if (!detalhe) return
    setSalvando(true)
    setDetErro("")
    setDetOk("")
    try {
      const campos = detalhe.campos
        .filter((c) => c.editavel)
        .map((c) => ({ nome: c.nome, valor: valores[c.nome] || "" }))
      await api("PUT", "/setup/caixas/" + detalhe.numcx, token, { campos })
      await abrirCaixa(detalhe.numcx)
      setDetOk("Caixa gravado no PCCAIXA.")
    } catch (e) {
      setDetErro(e instanceof Error ? e.message : String(e))
    } finally {
      setSalvando(false)
    }
  }

  async function alternarLiberacao() {
    if (!detalhe) return
    setDetErro("")
    try {
      const acao = detalhe.liberado ? "bloquear" : "liberar"
      await api("POST", "/setup/caixas/" + detalhe.numcx + "/" + acao, token)
      await abrirCaixa(detalhe.numcx)
    } catch (e) {
      setDetErro(e instanceof Error ? e.message : String(e))
    }
  }

  async function desvincular() {
    if (!detalhe) return
    setConfirmarDesvincular(false)
    setDetErro("")
    try {
      await api("POST", "/setup/caixas/" + detalhe.numcx + "/desvincular", token)
      await abrirCaixa(detalhe.numcx)
    } catch (e) {
      setDetErro(e instanceof Error ? e.message : String(e))
    }
  }

  useEffect(() => {
    if (location.search) history.replaceState(null, "", "/setup")
    api<{ urlPublica?: string }>("GET", "/status", "")
      .then((s) => {
        if (s.urlPublica) setUrlPublica(s.urlPublica)
      })
      .catch(() => undefined)
    if (token) void carregarFiliais(token)
  }, [])

  return (
    <div className="min-h-svh bg-background text-foreground">
      <header className="bg-[linear-gradient(120deg,#0e32c8_0%,#131d52_100%)] text-white shadow-md">
        <div className="mx-auto flex max-w-6xl flex-col gap-2 px-4 py-3 sm:flex-row sm:items-center sm:gap-3">
          <div className="flex min-w-0 items-center gap-3">
            <img src="/setup/logo.png" alt="Jurunense Homecenter" className="h-10 w-auto sm:h-11" />
            <div className="min-w-0">
              <div className="flex items-center gap-2 text-sm font-medium sm:text-base">
                <MonitorSmartphone className="size-4 shrink-0" aria-hidden="true" />
                <span>Gestao de caixas · smart POS</span>
              </div>
              <p className="mt-0.5 flex items-start gap-2 text-xs text-white/85 sm:text-sm">
                <Server className="mt-0.5 size-3.5 shrink-0" aria-hidden="true" />
                <span>Servidor {urlPublica || "—"} · rotina WinThor 551</span>
              </p>
            </div>
          </div>
          {token ? (
            <div className="flex items-center gap-2 text-sm sm:ml-auto">
              <User className="size-4" aria-hidden="true" />
              <span>{nomeSessao || "Sessao"}</span>
            </div>
          ) : null}
        </div>
      </header>

      <main className="mx-auto min-w-0 max-w-6xl px-4 py-5">
        {vista === "login" ? (
          <Card className="mx-auto mt-6 max-w-md">
            <CardHeader className="items-center text-center">
              <img src="/setup/jota.png" alt="Jurunense" className="mx-auto mb-2 h-20 w-auto rounded-xl" />
              <CardTitle>Entrar com WinThor</CardTitle>
              <CardDescription>
                Usuario e senha do WinThor (USUARIOBD). Precisa de acesso a rotina 551 na 530.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <form className="grid gap-4" onSubmit={entrar}>
                <div className="grid gap-2">
                  <Label htmlFor="usuario">Usuario</Label>
                  <Input
                    id="usuario"
                    autoComplete="username"
                    value={usuario}
                    onChange={(e) => setUsuario(e.target.value)}
                    required
                  />
                </div>
                <div className="grid gap-2">
                  <Label htmlFor="senha">Senha</Label>
                  <Input
                    id="senha"
                    type="password"
                    autoComplete="current-password"
                    value={senha}
                    onChange={(e) => setSenha(e.target.value)}
                    required
                  />
                </div>
                <Button type="submit" disabled={entrando} className="w-full">
                  <LogIn />
                  {entrando ? "Entrando..." : "Entrar"}
                </Button>
                {loginErro ? (
                  <Alert variant="destructive">
                    <AlertDescription>{loginErro}</AlertDescription>
                  </Alert>
                ) : null}
              </form>
            </CardContent>
          </Card>
        ) : null}

        {vista === "filiais" ? (
          <section className="grid gap-4">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <h1 className="flex items-center gap-2 text-xl font-semibold">
                <Building2 className="size-5" aria-hidden="true" />
                Escolha a filial
              </h1>
              <Button variant="outline" onClick={sair}>
                <LogOut />
                Sair
              </Button>
            </div>
            <p className="text-sm text-muted-foreground">Os caixas de cada filial vem do PCCAIXA do WinThor.</p>
            <div className="grid gap-3 md:grid-cols-[1.6fr_minmax(12rem,1fr)]">
              <div className="relative">
                <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  className="pl-8"
                  placeholder="Pesquisar filial, cidade ou UF"
                  value={pesqFilial}
                  onChange={(e) => setPesqFilial(e.target.value)}
                />
              </div>
              <Select value={filtroFilial} onValueChange={setFiltroFilial}>
                <SelectTrigger className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todas">Todas as filiais</SelectItem>
                  <SelectItem value="com">Com caixas</SelectItem>
                  <SelectItem value="sem">Sem caixas</SelectItem>
                </SelectContent>
              </Select>
            </div>
            {carregandoFiliais ? (
              <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                <Skeleton className="h-24" />
                <Skeleton className="h-24" />
                <Skeleton className="h-24" />
              </div>
            ) : (
              <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                {filiaisFiltradas.map((f) => (
                  <button
                    key={f.codigo}
                    type="button"
                    onClick={() => void escolherFilial(f.codigo)}
                    className="rounded-xl bg-card p-4 text-left ring-1 ring-foreground/10 transition hover:ring-primary/40 focus-visible:ring-3 focus-visible:ring-ring/50"
                  >
                    <div className="flex items-center gap-2 font-medium">
                      <Building2 className="size-4 text-primary" aria-hidden="true" />
                      Filial {f.codigo}
                    </div>
                    <div className="mt-1">{f.nome}</div>
                    <div className="text-sm text-muted-foreground">
                      {(f.cidade || "") + (f.uf ? "/" + f.uf : "")}
                      {f.caixas ? " · " + f.caixas + " caixa(s)" : ""}
                    </div>
                  </button>
                ))}
              </div>
            )}
            {!carregandoFiliais && !filiaisFiltradas.length ? (
              <p className="text-sm text-muted-foreground">Nenhuma filial com esse filtro.</p>
            ) : null}
            {filialErro ? (
              <Alert variant="destructive">
                <AlertDescription>{filialErro}</AlertDescription>
              </Alert>
            ) : null}
          </section>
        ) : null}

        {vista === "caixas" ? (
          <section className="grid gap-4">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <h1 className="flex items-center gap-2 text-xl font-semibold">
                <Store className="size-5" aria-hidden="true" />
                Caixas PCCAIXA · filial {filial}
                {filialAtual ? " · " + filialAtual.nome : ""}
              </h1>
              <div className="flex w-full flex-wrap gap-2 sm:w-auto">
                <Button
                  variant="outline"
                  onClick={() => {
                    setFilial("")
                    sessionStorage.removeItem("setupFilial")
                    setVista("filiais")
                  }}
                >
                  <Building2 />
                  Trocar filial
                </Button>
                <Button variant="outline" onClick={sair}>
                  <LogOut />
                  Sair
                </Button>
              </div>
            </div>
            <div className="grid max-w-md gap-2">
              <Label htmlFor="selFilial">Filial em trabalho</Label>
              <Select value={filial} onValueChange={(cod) => void escolherFilial(cod)}>
                <SelectTrigger id="selFilial" className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {filiais.map((f) => (
                    <SelectItem key={f.codigo} value={f.codigo}>
                      {f.codigo} - {f.nome}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <p className="text-sm text-muted-foreground">Selecione o caixa para editar o cadastro completo do WinThor.</p>
            <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
              <div className="relative md:col-span-2 xl:col-span-1">
                <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  className="pl-8"
                  placeholder="Pesquisar caixa, nome ou aparelho"
                  value={pesqCaixa}
                  onChange={(e) => setPesqCaixa(e.target.value)}
                />
              </div>
              <Select value={filtroPos} onValueChange={setFiltroPos}>
                <SelectTrigger className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todos">POS: todos</SelectItem>
                  <SelectItem value="ativo">Ativo</SelectItem>
                  <SelectItem value="liberado">Liberado</SelectItem>
                  <SelectItem value="bloqueado">Bloqueado</SelectItem>
                </SelectContent>
              </Select>
              <Select value={filtroDoc} onValueChange={setFiltroDoc}>
                <SelectTrigger className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todos">Documento: todos</SelectItem>
                  {docs.map((d) => (
                    <SelectItem key={d} value={d}>
                      {d}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
              <Select value={filtroPosicao} onValueChange={setFiltroPosicao}>
                <SelectTrigger className="w-full">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todas">Posicao: todas</SelectItem>
                  {posicoes.map((p) => (
                    <SelectItem key={p} value={p}>
                      {p}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            {carregandoCaixas ? (
              <Skeleton className="h-48" />
            ) : (
              <>
                <div className="hidden min-w-0 lg:block">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Caixa</TableHead>
                        <TableHead>Nome</TableHead>
                        <TableHead>Serie</TableHead>
                        <TableHead>Documento</TableHead>
                        <TableHead>Posicao</TableHead>
                        <TableHead>Operador</TableHead>
                        <TableHead>POS</TableHead>
                        <TableHead>Aparelho</TableHead>
                        <TableHead />
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {caixasFiltrados.map((c) => (
                        <TableRow key={c.numcx} className="cursor-pointer" onClick={() => void abrirCaixa(c.numcx)}>
                          <TableCell className="font-medium">{c.numcx}</TableCell>
                          <TableCell>{c.nome}</TableCell>
                          <TableCell>{c.numcxfiscal}</TableCell>
                          <TableCell>{c.tipodocfiscal || "—"}</TableCell>
                          <TableCell>{c.posicao || "—"}</TableCell>
                          <TableCell>{c.operador || "—"}</TableCell>
                          <TableCell>
                            <BadgePos caixa={c} />
                          </TableCell>
                          <TableCell>{c.serialVinculado || "—"}</TableCell>
                          <TableCell>
                            <div className="flex gap-2" onClick={(e) => e.stopPropagation()}>
                              <Button size="sm" onClick={() => void abrirCaixa(c.numcx)}>
                                <Pencil />
                                Editar
                              </Button>
                              <Button size="sm" variant="outline" onClick={() => void mostrarQr(c.numcx)}>
                                <QrCode />
                                QR
                              </Button>
                            </div>
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </div>
                <div className="grid gap-3 lg:hidden">
                  {caixasFiltrados.map((c) => (
                    <Card key={c.numcx} size="sm">
                      <CardHeader>
                        <CardTitle>
                          {c.numcx} · {c.nome}
                        </CardTitle>
                        <CardDescription>
                          Serie {c.numcxfiscal} · {c.tipodocfiscal || "sem documento"} · posicao {c.posicao || "—"}
                        </CardDescription>
                      </CardHeader>
                      <CardContent className="grid gap-3">
                        <div className="flex items-center justify-between gap-2 text-sm">
                          <span>{c.operador || "Sem operador"}</span>
                          <BadgePos caixa={c} />
                        </div>
                        <div className="text-sm text-muted-foreground">{c.serialVinculado || "Sem aparelho"}</div>
                        <div className="grid grid-cols-2 gap-2">
                          <Button onClick={() => void abrirCaixa(c.numcx)}>
                            <Pencil />
                            Editar
                          </Button>
                          <Button variant="outline" onClick={() => void mostrarQr(c.numcx)}>
                            <QrCode />
                            QR
                          </Button>
                        </div>
                      </CardContent>
                    </Card>
                  ))}
                </div>
              </>
            )}
            {!carregandoCaixas && !caixas.length ? (
              <p className="text-sm text-muted-foreground">Nenhum caixa no PCCAIXA desta filial.</p>
            ) : null}
            {!carregandoCaixas && caixas.length > 0 && !caixasFiltrados.length ? (
              <p className="text-sm text-muted-foreground">Nenhum caixa com esse filtro.</p>
            ) : null}
            {listaErro ? (
              <Alert variant="destructive">
                <AlertDescription>{listaErro}</AlertDescription>
              </Alert>
            ) : null}
          </section>
        ) : null}

        {vista === "caixa" && detalhe ? (
          <section className="grid gap-4">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <h1 className="flex items-center gap-2 text-xl font-semibold">
                <Store className="size-5" aria-hidden="true" />
                {(detalhe.nome || "Caixa " + detalhe.numcx) + " · " + detalhe.numcx}
              </h1>
              <div className="flex flex-wrap gap-2">
                <Button
                  variant="outline"
                  onClick={() => {
                    setVista("caixas")
                    void escolherFilial(filial)
                  }}
                >
                  <ArrowLeft />
                  Voltar
                </Button>
                <Button onClick={() => void salvarCaixa()} disabled={salvando}>
                  <Save />
                  {salvando ? "Salvando..." : "Salvar"}
                </Button>
                <Button onClick={() => void mostrarQr(detalhe.numcx)}>
                  <QrCode />
                  QR
                </Button>
                <Button variant="outline" onClick={() => void alternarLiberacao()}>
                  {detalhe.liberado ? <Lock /> : <LockOpen />}
                  {detalhe.liberado ? "Bloquear" : "Liberar"}
                </Button>
                <Button
                  variant="outline"
                  disabled={!detalhe.ativo}
                  onClick={() => setConfirmarDesvincular(true)}
                >
                  <Unlink />
                  Desvincular
                </Button>
              </div>
            </div>
            <p className="text-sm text-muted-foreground">
              Filial {detalhe.codfilial}
              {detalhe.filialNome ? " · " + detalhe.filialNome : ""}
              {" · POS " + (detalhe.ativo ? "ativo" : detalhe.liberado ? "liberado" : "bloqueado")}
              {detalhe.serialVinculado ? " · " + detalhe.serialVinculado : ""}
              {detalhe.operador ? " · operador " + detalhe.operador : ""}
            </p>
            <div className="relative max-w-md">
              <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                className="pl-8"
                placeholder="Pesquisar campo do PCCAIXA"
                value={pesqCampo}
                onChange={(e) => setPesqCampo(e.target.value)}
              />
            </div>
            <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
              {camposVisiveis.map((campo) => (
                <div key={campo.nome} className="grid gap-1.5 rounded-xl bg-card p-3 ring-1 ring-foreground/10">
                  <Label htmlFor={"campo-" + campo.nome}>{campo.nome}</Label>
                  <Input
                    id={"campo-" + campo.nome}
                    value={valores[campo.nome] || ""}
                    readOnly={!campo.editavel}
                    inputMode={campo.tipo === "numero" ? "decimal" : undefined}
                    maxLength={campo.tamanho > 0 && campo.tipo === "texto" ? campo.tamanho : undefined}
                    onChange={(e) =>
                      setValores((atual) => ({ ...atual, [campo.nome]: e.target.value }))
                    }
                  />
                </div>
              ))}
            </div>
            {detErro ? (
              <Alert variant="destructive">
                <AlertDescription>{detErro}</AlertDescription>
              </Alert>
            ) : null}
            {detOk ? (
              <Alert>
                <AlertDescription>{detOk}</AlertDescription>
              </Alert>
            ) : null}
          </section>
        ) : null}
      </main>

      <Dialog open={qrAberto} onOpenChange={setQrAberto}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>
              {(qrCaixa?.nome || "") + " - caixa " + (qrCaixa?.numcx || "")}
            </DialogTitle>
            <DialogDescription>
              No POS: Configurar - Ler QR. O aparelho conecta sozinho com a assinatura.
            </DialogDescription>
          </DialogHeader>
          <div
            className="mx-auto w-[min(260px,70vw)] [&_svg]:h-auto [&_svg]:w-full"
            dangerouslySetInnerHTML={{ __html: qrCaixa?.svg || "" }}
          />
          <p className="break-all text-center text-xs text-muted-foreground">{qrCaixa?.texto}</p>
          <DialogFooter>
            <Button variant="outline" onClick={() => setQrAberto(false)}>
              Fechar
            </Button>
            <Button onClick={() => window.print()}>
              <Printer />
              Imprimir
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <AlertDialog open={confirmarDesvincular} onOpenChange={setConfirmarDesvincular}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Desvincular aparelho?</AlertDialogTitle>
            <AlertDialogDescription>
              O POS deixa de usar este caixa ate ler o QR de novo.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancelar</AlertDialogCancel>
            <AlertDialogAction onClick={() => void desvincular()}>Desvincular</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  )
}
