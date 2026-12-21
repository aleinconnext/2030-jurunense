const path = require("path");
const express = require("express");
const { ErroTotem } = require("./erro");
const { modoLoja, caminhoRenderer } = require("./config");

function criarServidor(totem) {
  const app = express();
  app.use(express.json({ limit: "4mb" }));

  let cadeia = Promise.resolve();
  const comLock = (fn) => {
    const prox = cadeia.then(fn, fn);
    cadeia = prox.catch(() => {});
    return prox;
  };

  const rota = (fn) => async (req, res, next) => {
    try {
      const valor = await comLock(() => fn(req, res));
      if (!res.headersSent) res.json(valor);
    } catch (e) {
      next(e);
    }
  };

  app.get("/status", (_req, res) => {
    res.json({ ok: true, servico: "autosservico-jurunense", modo: totem.cfg.modo, serial: totem.cfg.serial });
  });
  app.get("/totem/estado", rota(() => totem.jsonEstado()));
  app.post("/totem/preparar", rota(() => totem.prepararLoja()));
  app.post("/totem/configurar", rota((req) => totem.aplicarConexao(req.body.conexao || req.body.texto || "", req.body.serial)));
  app.post("/totem/carga", rota((req) => totem.cargaManual(req.body || {})));
  app.post("/totem/sync", rota(() => totem.sincronizar()));
  app.post("/totem/login", rota((req) => totem.login(req.body.matricula, req.body.senha || "")));
  app.post("/sessao/login", rota((req) => totem.login(req.body.matricula, req.body.senha || "")));
  app.post("/sessao/logout", rota((req) => totem.logout(req.body.senha || "")));
  app.get("/sessao", rota(() => totem.sessao()));
  app.get("/totem/parametros", rota(() => totem.parametrosPublicos()));
  app.put("/totem/parametros", rota((req) => totem.gravarParametrosLocais(req.body || {})));
  app.post("/totem/caixa/login", rota((req) => totem.loginCaixa(req.body.matricula, req.body.senha || "")));
  app.post("/totem/caixa/sair", rota(() => totem.sairCaixa()));
  app.get("/totem/produto-qualquer", rota(() => totem.produtoQualquer()));
  app.post("/totem/atendente", rota(() => {
    totem.chamados += 1;
    return { ok: true, chamados: totem.chamados, mensagem: "Um atendente foi chamado." };
  }));
  app.post("/compra/iniciar", rota(() => totem.iniciar()));
  app.get("/compra/atual", rota(() => totem.compraJson()));
  app.delete("/compra/atual", rota((req) => totem.cancelar(req.body || {})));
  app.post("/compra/item", rota((req) => totem.adicionar(req.body.codigo, Number(req.body.qtd == null ? 1 : req.body.qtd))));
  app.put("/compra/item/:codigo", rota((req) => totem.alterarQtd(req.params.codigo, Number(req.body.delta || 0), req.body || {})));
  app.delete("/compra/item/:codigo", rota((req) => totem.remover(req.params.codigo, req.body || {})));
  app.put("/compra/cpf", rota((req) => totem.cpf(req.body.cpf || "")));
  app.post("/compra/pix", rota((req) => totem.iniciarPix(req.body.forma || "pix", req.body.valor)));
  app.get("/compra/pix", rota(() => totem.statusPix()));
  app.post("/compra/pix/cancelar", rota(() => totem.cancelarPixPendente()));
  app.post("/compra/pix/demo", rota(() => {
    if (modoLoja(totem.cfg)) throw new ErroTotem(422, "O Pix desta compra é do Payment Hub. Aguarde a confirmação.");
    return totem.confirmarPixDemo();
  }));
  app.post("/compra/cartao", rota((req) =>
    totem.pagarCartao(
      req.body.forma,
      req.body.parcelas == null ? 1 : req.body.parcelas,
      req.body.aprovado !== false,
      req.body.motivo || "",
      req.body.valor
    )
  ));
  app.post("/compra/finalizar", rota(async () => {
    const r = await totem.finalizar();
    try {
      await totem.sincronizar();
    } catch (_) {}
    return r;
  }));
  app.post("/gaiola/ler", rota((req) => totem.lerGaiola(req.body.codigo, req.body.gaiola == null ? 1 : req.body.gaiola)));

  app.use(express.static(caminhoRenderer(totem.cfg)));
  app.get("*", (_req, res) => {
    res.sendFile(path.join(caminhoRenderer(totem.cfg), "index.html"));
  });

  app.use((err, _req, res, _next) => {
    const status = err instanceof ErroTotem ? err.status : err.status || 500;
    res.status(status).json({ erro: err.mensagem || err.message || "Erro no totem." });
  });

  return { app, modoLoja: modoLoja(totem.cfg) };
}

function ouvir(app, porta) {
  return new Promise((resolve, reject) => {
    const srv = app.listen(porta, "127.0.0.1", () => resolve(srv));
    srv.requestTimeout = 0;
    srv.headersTimeout = 0;
    srv.timeout = 0;
    srv.on("error", reject);
  });
}

module.exports = { criarServidor, ouvir };
