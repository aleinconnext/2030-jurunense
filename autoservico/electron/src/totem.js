const crypto = require("crypto");
const QRCode = require("qrcode");
const { Banco, agoraSql, hoje } = require("./banco");
const { garantirDemo } = require("./catalogo");
const { ApiLoja } = require("./api-loja");
const { AvisosHub } = require("./canal-hub");
const certificado = require("./certificado");
const { modoLoja, caminhoBanco, salvarLocais } = require("./config");
const { parse: parseQr, basesParaTentar } = require("./config-qr");
const { pedidoCarga } = require("./carga-grupos");
const { ErroTotem, regra, conflito, naoEncontrado } = require("./erro");
const { parseCupom, codigoCupom } = require("./gaiola");
const nfce = require("./nfce");
const nfceXml = require("./nfce-xml");
const { arred, cpfValido, compraVazia, total, pago, falta, valorPagamento } = require("./venda");

const COLUNAS_DO_POS = [
  "PROXNUMAUX",
  "PROXNUMCOO",
  "ULTIMAATUCLI",
  "ULTIMAATUPROD",
  "ULTIMAATUPRECO",
  "DATAHORAULTIMACARGA",
  "DATAHORA_PRIMEIRODOCUMENTO_ECF",
  "CODFUNC",
  "DTINICIO",
  "DTFIM",
];

function hashSenha(serial, codFunc, senha) {
  const txt = String(serial || "").trim().toUpperCase() + "|" + Number(codFunc) + "|" + String(senha || "").trim().toUpperCase();
  return crypto.createHash("sha256").update(txt, "utf8").digest("hex").toUpperCase();
}

function textoJson(v, chave) {
  if (!v || v[chave] == null) return "";
  return String(v[chave]);
}

function emitenteDe(ctx) {
  const e = (ctx && ctx.emitente) || {};
  return {
    cnpj: textoJson(e, "cnpj"),
    ie: textoJson(e, "ie"),
    nome: textoJson(e, "nome"),
    endereco: textoJson(e, "endereco"),
    numero: textoJson(e, "numero"),
    bairro: textoJson(e, "bairro"),
    cidade: textoJson(e, "cidade"),
    codIbge: Number(e.codIbge || 0),
    uf: textoJson(e, "uf") || "PA",
    cUF: Number(e.cUF || 15),
    cep: textoJson(e, "cep"),
    fone: textoJson(e, "fone"),
    crt: textoJson(e, "crt") || "3",
  };
}

function configNfceDe(ctx, seriePadrao) {
  const n = (ctx && ctx.nfce) || {};
  return {
    tpAmb: textoJson(n, "tpAmb") || "2",
    serie: Number(n.serie || seriePadrao),
    verProc: textoJson(n, "verProc") || "PDV2030-JURUNENSE",
    idCsc: textoJson(n, "idCSC"),
    csc: textoJson(n, "csc"),
    urlQr: textoJson(n, "urlQrCode"),
    urlChave: textoJson(n, "urlChave"),
  };
}

async function qrPngBase64(texto) {
  const buf = await QRCode.toBuffer(String(texto), { type: "png", width: 280, margin: 1 });
  return buf.toString("base64");
}

class Totem {
  constructor(cfg) {
    this.cfg = cfg;
    this.banco = new Banco(caminhoBanco(cfg));
    if (!modoLoja(cfg)) garantirDemo(this.banco, cfg);
    const tok = this.banco.config("token");
    this.api = tok ? new ApiLoja(cfg.urlApi) : null;
    if (this.api && tok) this.api.token = tok;
    this.compra = compraVazia();
    this.pixTransacao = "";
    this.pixValor = 0;
    this.pixForma = "pix";
    this.pixDemo = true;
    this.ultima = null;
    this.chamados = 0;
    this.servidorOk = false;
    this.cargaOk = !modoLoja(cfg);
    this.avisoCarga = "";
    this.cert = null;
    this.hub = new AvisosHub();
    this.operador = null;
    this.atendente = null;
    this.preparando = false;
  }

  jsonEstado() {
    const formas = this.formasDoTotem();
    return {
      modo: this.cfg.modo,
      loja: { nome: this.cfg.lojaNome, filial: this.cfg.filialNome, filialCodigo: this.cfg.codFilial },
      caixa: { numcx: this.cfg.numCx, serial: this.cfg.serial, gaiola: this.cfg.gaiola },
      servidorOk: this.servidorOk,
      cargaOk: this.cargaOk || !modoLoja(this.cfg),
      avisoCarga: this.avisoCarga,
      precisaConfigurar: this.precisaConfigurar(),
      logado: !modoLoja(this.cfg) || !!this.operador,
      operador: this.operador ? { matricula: this.operador.codFunc, nome: this.operador.nome } : null,
      atendente: this.atendente ? { matricula: this.atendente.codFunc, nome: this.atendente.nome } : null,
      hubLigado: this.hub.ligado,
      pixHabilitado: formas.some((f) => f.id === "pix" || f.id === "carteira"),
      formas,
      ociosoSegundos: this.cfg.ociosoSegundos,
      avisoSegundos: this.cfg.avisoSegundos,
      pixTimeoutSegundos: this.cfg.pixTimeoutSegundos,
      compra: this.compraJson(),
      chamados: this.chamados,
      fila: this.banco.qtdePendentes(),
      ultimaCarga: this.banco.parametro("DATAHORAULTIMACARGA") || "",
      cpfObrigatorio: this.cpfObrigatorio(),
      parametros: this.parametrosPublicos(),
    };
  }

  flagParam(nome, caixaChave) {
    const local = String(this.banco.parametro(nome) || "").trim().toUpperCase();
    if (local) return local;
    try {
      const ctx = JSON.parse(this.banco.config("contexto") || "{}");
      const v = ctx.caixa && caixaChave ? ctx.caixa[caixaChave] : "";
      return String(v == null ? "" : v).trim().toUpperCase();
    } catch (_) {
      return "";
    }
  }

  parametrosPublicos() {
    return {
      cancelarItem: this.flagParam("CANCELARITEM", "cancelarItem") || "S",
      cancelarVenda: this.flagParam("CANCELARVENDA", "cancelarVenda") || "S",
      controlarAberturaCx: this.flagParam("CONTROLARABERTURACX") || "N",
      consumidorFinal: Number(this.banco.parametro("CONSUMIDORFINAL") || 1) || 1,
      codVendedor: Number(this.banco.parametro("CODVENDEDOR") || 0) || 0,
      solicitaCpfCnpj: this.flagParam("SOLICITACPFCNPJECF") || "N",
      valorObrigCpf: Number(this.banco.parametro("VALOROBRIGDIGCPFCNPJ") || 0) || 0,
      utilizaPaymentHub: this.flagParam("UTILIZAPAYMENTHUB") || "N",
      tipoImp: this.flagParam("TIPOIMP") || "E",
      senhaSangSupr: this.flagParam("SENHASANGSUPR") || "N",
      ociosoSegundos: this.cfg.ociosoSegundos,
      avisoSegundos: this.cfg.avisoSegundos,
      pixTimeoutSegundos: this.cfg.pixTimeoutSegundos,
      listarCarteiraDigital: this.cfg.listarCarteiraDigital ? "S" : "N",
      gaiola: this.cfg.gaiola,
      tela: this.cfg.tela,
      telaCheia: this.cfg.telaCheia,
    };
  }

  senhaConfere(codFunc, senha) {
    const op = this.banco.operador(codFunc);
    if (!op) return false;
    const hash = String(op.SENHA || "");
    return !!hash && hash.toUpperCase() === hashSenha(this.cfg.serial, Number(op.CODFUNC), senha);
  }

  autorizar(supervisor, motivo) {
    const mat = Number((supervisor && supervisor.matricula) || 0);
    const senha = (supervisor && supervisor.senha) || "";
    if (mat <= 0) throw new ErroTotem(403, `${motivo}: precisa da senha do supervisor.`);
    if (!this.senhaConfere(mat, senha)) throw new ErroTotem(403, "Usuário/Senha não Autorizado");
    return mat;
  }

  exigirAtendente() {
    if (!modoLoja(this.cfg)) return;
    this.exigirSessao();
    if (!this.atendente) throw new ErroTotem(403, "Chame o atendente para esta operação.");
  }

  exigirCancelamento(tipo, corpo) {
    if (!modoLoja(this.cfg)) return 0;
    this.exigirAtendente();
    const flag = tipo === "item" ? this.flagParam("CANCELARITEM", "cancelarItem") || "S" : this.flagParam("CANCELARVENDA", "cancelarVenda") || "S";
    if (flag === "S") return this.atendente.codFunc;
    return this.autorizar(corpo && corpo.supervisor, tipo === "item" ? "Cancelar item" : "Cancelar venda");
  }

  codCliVenda() {
    return Number(this.banco.parametro("CONSUMIDORFINAL") || 0) || 1;
  }

  codVendVenda() {
    const cadastro = Number(this.banco.parametro("CODVENDEDOR") || 0);
    if (cadastro > 0) return cadastro;
    if (this.operador && this.operador.codVend > 0) return this.operador.codVend;
    return 1;
  }

  compraJson() {
    return {
      aberta: this.compra.aberta,
      itens: this.compra.itens.map((i) => ({
        codigo: i.codigo,
        descricao: i.descricao,
        ean: i.ean,
        qtd: i.qtd,
        preco: i.preco,
        total: i.total,
      })),
      total: total(this.compra),
      pago: pago(this.compra),
      falta: falta(this.compra),
      pagamentos: this.compra.pagamentos.map((p) => ({
        forma: p.forma,
        descricao: p.descricao,
        valor: p.valor,
      })),
      cpf: this.compra.cpf,
      qtd: this.compra.itens.reduce((s, i) => s + i.qtd, 0),
    };
  }

  precisaConfigurar() {
    return modoLoja(this.cfg) && !String(this.cfg.conexao || "").trim();
  }

  exigirSessao() {
    if (!modoLoja(this.cfg)) return;
    if (this.precisaConfigurar()) {
      throw regra("Leia o QR do caixa gerado em /setup da API da loja.");
    }
    if (!this.cargaOk) throw regra("O totem ainda não tem carga de dados. Faça a carga com o servidor da loja.");
    if (!this.operador) throw regra("Faça o login do operador para abrir o caixa.");
  }

  login(matricula, senha) {
    if (!modoLoja(this.cfg)) {
      this.operador = { codFunc: this.cfg.codFunc, nome: "CAIXA TOTEM", senhaHash: "", codVend: 1, codSup: 1 };
      return { token: "local", operador: { matricula: this.operador.codFunc, nome: this.operador.nome } };
    }
    if (this.precisaConfigurar()) {
      throw regra("Leia o QR do caixa gerado em /setup da API da loja.");
    }
    if (!this.cargaOk) throw regra("O totem ainda não tem carga de dados. Faça a carga com o servidor da loja.");
    const mat = Number(matricula);
    const op = this.banco.operador(mat);
    if (!op) throw regra("Operador não encontrado ou inativo.");
    const hash = String(op.SENHA || "");
    if (!hash || hash.toUpperCase() !== hashSenha(this.cfg.serial, Number(op.CODFUNC), senha)) {
      throw regra("Senha inválida.");
    }
    this.operador = {
      codFunc: Number(op.CODFUNC),
      nome: String(op.NOME || "").trim(),
      senhaHash: hash,
      codVend: Number(op.CODVEND || 0),
      codSup: Number(op.CODSUP || 0),
    };
    this.cfg.codFunc = this.operador.codFunc;
    this.atendente = null;
    this.abrirCaixa();
    return { token: "local", operador: { matricula: this.operador.codFunc, nome: this.operador.nome } };
  }

  sessao() {
    this.exigirSessao();
    return {
      operador: { matricula: this.operador.codFunc, nome: this.operador.nome },
      caixa: { numcx: this.cfg.numCx, filial: this.cfg.codFilial },
      pixHabilitado: this.formasDoTotem().some((f) => f.id === "pix" || f.id === "carteira"),
    };
  }

  logout(senha) {
    if (!modoLoja(this.cfg)) {
      this.operador = null;
      this.atendente = null;
      return { ok: true };
    }
    if (!this.operador) throw regra("Não há operador logado.");
    if (this.compra.aberta && this.compra.itens.length) {
      throw conflito("Existe uma venda iniciada. Finalize ou cancele a venda antes de sair.");
    }
    if (!this.senhaConfere(this.operador.codFunc, senha)) throw regra("Senha inválida.");
    this.banco.garantirColunaParametro("DTFIM");
    this.banco.definirParametro("DTFIM", agoraSql());
    const id = `fechamento-${crypto.randomUUID()}`;
    this.banco.enfileirar("fechamento", id, { codFunc: this.operador.codFunc });
    this.operador = null;
    this.atendente = null;
    this.compra = compraVazia();
    this.pixTransacao = "";
    return { ok: true };
  }

  loginCaixa(matricula, senha) {
    if (!modoLoja(this.cfg)) {
      this.atendente = { codFunc: this.cfg.codFunc, nome: "CAIXA TOTEM" };
      return { atendente: { matricula: this.atendente.codFunc, nome: this.atendente.nome } };
    }
    this.exigirSessao();
    const mat = Number(matricula);
    if (!this.senhaConfere(mat, senha)) throw regra("Senha inválida.");
    const op = this.banco.operador(mat);
    this.atendente = { codFunc: Number(op.CODFUNC), nome: String(op.NOME || "").trim() };
    return { atendente: { matricula: this.atendente.codFunc, nome: this.atendente.nome } };
  }

  sairCaixa() {
    this.atendente = null;
    return { ok: true };
  }

  gravarParametrosLocais(corpo) {
    this.exigirAtendente();
    if (corpo.ociosoSegundos != null) this.cfg.ociosoSegundos = Math.max(15, Number(corpo.ociosoSegundos) || 60);
    if (corpo.avisoSegundos != null) this.cfg.avisoSegundos = Math.max(5, Number(corpo.avisoSegundos) || 15);
    if (corpo.pixTimeoutSegundos != null) this.cfg.pixTimeoutSegundos = Math.max(30, Number(corpo.pixTimeoutSegundos) || 120);
    if (corpo.gaiola != null) this.cfg.gaiola = Math.max(1, Number(corpo.gaiola) || 1);
    if (corpo.listarCarteiraDigital != null) {
      const flag = String(corpo.listarCarteiraDigital).toUpperCase();
      this.cfg.listarCarteiraDigital = ["S", "SIM", "1", "TRUE"].includes(flag);
    }
    salvarLocais(this.cfg);
    return this.parametrosPublicos();
  }

  async cargaManual(corpo) {
    this.exigirAtendente();
    if (this.compra.aberta && this.compra.itens.length) {
      throw conflito("Existe uma venda iniciada. Finalize ou cancele a venda antes da carga.");
    }
    let pedido;
    try {
      pedido = pedidoCarga(corpo);
    } catch (e) {
      throw regra(e.message || "Grupo de carga inválido.");
    }
    if (pedido.seletiva && !pedido.completa && !pedido.flags.length) {
      throw regra("Marque ao menos um grupo para atualizar.");
    }
    if (!modoLoja(this.cfg)) return { cargaOk: true, modo: "demo", pendente: false, linhas: {} };
    return this.executarCarga(pedido.completa, pedido.flags);
  }

  iniciar() {
    this.exigirSessao();
    if (modoLoja(this.cfg) && !this.cargaOk) {
      throw regra("O totem ainda não tem carga de dados. Faça a carga com o servidor da loja.");
    }
    this.compra = {
      aberta: true,
      itens: [],
      pagamentos: [],
      cpf: null,
      horaInicio: new Date().toISOString().slice(0, 19),
    };
    this.pixTransacao = "";
    this.pixValor = 0;
    return this.compraJson();
  }

  cancelarPixPendente() {
    this.exigirCompra();
    this.pixTransacao = "";
    this.pixValor = 0;
    this.pixDemo = false;
    this.hub.parar();
    return this.compraJson();
  }

  adicionar(codigo, qtd) {
    this.exigirCompra();
    if (this.compra.pagamentos.length) throw conflito("A venda já tem pagamento. Não é possível incluir itens.");
    if (!(qtd > 0)) throw regra("Quantidade inválida.");
    const p = this.banco.buscarProduto(codigo, this.cfg);
    if (!p) throw naoEncontrado("Não reconhecemos este produto. Passe o código de barras de novo ou chame o atendente.");
    if (p.proibidaVenda) throw regra("Venda proibida para este produto.");
    const grupo = p.grupo.toLowerCase();
    if (grupo.includes("combust") || grupo.includes("lubrific")) {
      throw naoEncontrado("Não reconhecemos este produto. Passe o código de barras de novo ou chame o atendente.");
    }
    if (Math.abs(qtd - Math.round(qtd)) > 1e-9 && !p.aceitaFracao) throw regra("Este produto não aceita venda fracionada.");
    const ja = this.compra.itens.filter((i) => i.codigo === p.codprod).reduce((s, i) => s + i.qtd, 0);
    if (p.saldo > 0 && ja + qtd > p.saldo) {
      const restam = Math.max(0, p.saldo - ja);
      const un = Math.abs(restam - 1) < 1e-9 ? "unidade" : "unidades";
      throw regra(`Só temos ${restam.toFixed(0)} ${un} deste produto.`);
    }
    const item = this.compra.itens.find((i) => i.codigo === p.codprod);
    if (item) {
      item.qtd += qtd;
      item.total = arred(item.preco * item.qtd, 2);
    } else {
      this.compra.itens.push({
        codigo: p.codprod,
        descricao: p.descricao,
        ean: p.codbarra,
        qtd,
        preco: p.preco,
        total: arred(p.preco * qtd, 2),
        produto: p,
      });
    }
    return { compra: this.compraJson(), ultimo: { descricao: p.descricao, preco: p.preco } };
  }

  alterarQtd(codigo, delta, corpo) {
    this.exigirCompra();
    if (this.compra.pagamentos.length) throw conflito("A venda já tem pagamento. Não é possível incluir itens.");
    const idx = this.compra.itens.findIndex((i) => i.codigo === Number(codigo));
    if (idx < 0) throw naoEncontrado("Item não encontrado.");
    const nova = this.compra.itens[idx].qtd + delta;
    if (nova < this.compra.itens[idx].qtd) this.exigirCancelamento("item", corpo || {});
    if (nova <= 0) this.compra.itens.splice(idx, 1);
    else {
      const saldo = this.compra.itens[idx].produto.saldo;
      if (saldo > 0 && nova > saldo) {
        const un = Math.abs(saldo - 1) < 1e-9 ? "unidade" : "unidades";
        throw regra(`Só temos ${saldo.toFixed(0)} ${un} deste produto.`);
      }
      this.compra.itens[idx].qtd = nova;
      this.compra.itens[idx].total = arred(this.compra.itens[idx].preco * nova, 2);
    }
    return this.compraJson();
  }

  remover(codigo, corpo) {
    this.exigirCompra();
    if (this.compra.pagamentos.length) throw conflito("A venda já tem pagamento. Não é possível cancelar itens.");
    this.exigirCancelamento("item", corpo || {});
    this.compra.itens = this.compra.itens.filter((i) => i.codigo !== Number(codigo));
    return this.compraJson();
  }

  cancelar(corpo) {
    if (!this.compra.aberta) return this.compraJson();
    if (this.compra.pagamentos.some((p) => p.forma !== "dinheiro")) {
      throw conflito("A venda tem pagamento eletrônico. Estorne o pagamento antes de cancelar.");
    }
    if (this.compra.itens.length) this.exigirCancelamento("venda", corpo || {});
    this.compra = compraVazia();
    this.pixTransacao = "";
    this.pixValor = 0;
    return this.compraJson();
  }

  cpf(cpf) {
    this.exigirCompra();
    const d = String(cpf || "").replace(/\D/g, "");
    if (!d) this.compra.cpf = null;
    else if (cpfValido(d)) this.compra.cpf = d;
    else throw regra("CPF inválido.");
    return this.compraJson();
  }

  produtoQualquer() {
    const p = this.banco.produtoAleatorio(this.cfg);
    if (!p) throw naoEncontrado("Não há produto no catálogo.");
    return { ean: p.codbarra, descricao: p.descricao, preco: p.preco };
  }

  cpfObrigatorio() {
    const p = this.parametrosPublicos();
    if (p.solicitaCpfCnpj === "S") return true;
    return p.valorObrigCpf > 0 && total(this.compra) >= p.valorObrigCpf;
  }

  formasDoTotem() {
    return this.banco.formasLiberadas({ listarCarteiraDigital: this.cfg.listarCarteiraDigital });
  }

  valorDestePagamento(valor) {
    const saldo = falta(this.compra);
    if (saldo <= 0) throw conflito("A venda já está paga.");
    const informado = valorPagamento(valor, saldo);
    if (!(informado > 0)) throw regra("Informe o valor deste pagamento.");
    if (informado - saldo > 0.009) throw regra("O valor não pode ser maior que o saldo da venda.");
    return informado;
  }

  formaLiberada(forma) {
    return this.formasDoTotem().some((f) => f.id === forma);
  }

  async iniciarPix(forma, valor) {
    this.exigirCompra();
    if (!this.compra.itens.length) throw conflito("A venda não tem itens.");
    if (this.cpfObrigatorio() && !this.compra.cpf) throw regra("Informe o CPF na nota para continuar.");
    const escolhida = forma || "pix";
    if (!this.formaLiberada(escolhida)) throw regra("Esta forma de pagamento não está liberada neste totem.");
    if (this.pixTransacao) throw conflito("Já existe um pagamento do Hub aguardando confirmação.");
    const cobrado = this.valorDestePagamento(valor);
    this.pixForma = escolhida;
    this.pixValor = cobrado;
    if (modoLoja(this.cfg)) {
      if (!this.api) throw regra("Configure o servidor da loja para cobrar no Payment Hub.");
      if (!this.servidorOk) {
        throw new ErroTotem(503, "Filial não parametrizada para utilizar Hub de pagamentos. Configure na rotina 535.");
      }
      const carteira = (this.banco.carteiraPix() || {}).nome || "pix";
      let r;
      try {
        r = await this.api.criarPix(cobrado, this.cfg.codFunc, carteira);
      } catch (e) {
        if (e.status === 401) {
          await this.reregistrar();
          r = await this.api.criarPix(cobrado, this.cfg.codFunc, carteira);
        } else throw e;
      }
      this.pixTransacao = r.transacao || "";
      this.hub.acompanhar(this.pixTransacao, this.pixForma);
      this.pixDemo = false;
      return {
        valor: cobrado,
        transacao: this.pixTransacao,
        qrcodePngBase64: r.qrcodePngBase64 || "",
        demo: false,
        nomeCarteira: carteira,
      };
    }
    this.pixTransacao = `DEMO-${crypto.randomUUID()}`;
    this.pixDemo = true;
    const payload = `PIX-DEMO|${this.cfg.serial}|${cobrado.toFixed(2)}|${this.pixTransacao}`;
    return {
      valor: cobrado,
      transacao: this.pixTransacao,
      qrcodePngBase64: await qrPngBase64(payload),
      demo: true,
      nomeCarteira: "pix",
    };
  }

  async statusPix() {
    this.exigirCompra();
    if (!this.pixTransacao) throw conflito("Não há pagamento do Hub aguardando confirmação.");
    if (this.pixDemo) return { status: "aguardando", transacao: this.pixTransacao, demo: true };
    const aviso = this.hub.aviso(this.pixTransacao);
    if (aviso && aviso.status === "aprovado") {
      this.aplicarPixAprovado(aviso);
      this.hub.parar();
      return { ...aviso, canal: "websocket", compra: this.compraJson() };
    }
    if (aviso && (aviso.status === "cancelado" || aviso.status === "recusado")) {
      this.pixTransacao = "";
      this.pixValor = 0;
      this.hub.parar();
      return { ...aviso, canal: "websocket", compra: this.compraJson() };
    }
    let st;
    try {
      st = await this.api.statusPix(this.pixTransacao);
    } catch (e) {
      if (e.status === 401) {
        await this.reregistrar();
        st = await this.api.statusPix(this.pixTransacao);
      } else throw e;
    }
    if (st.status === "aprovado") {
      this.aplicarPixAprovado(st);
      this.hub.parar();
    } else if (st.status === "cancelado") {
      this.pixTransacao = "";
      this.pixValor = 0;
      this.hub.parar();
    }
    return { ...st, canal: "http", compra: this.compraJson() };
  }

  confirmarPixDemo() {
    if (modoLoja(this.cfg) || !this.pixDemo) throw regra("O Pix desta compra é do Payment Hub. Aguarde a confirmação.");
    this.aplicarPixAprovado({ nsu: "DEMO", processador: "DEMO", transacao: this.pixTransacao });
    return { status: "aprovado", compra: this.compraJson() };
  }

  aplicarPixAprovado(st) {
    if (this.compra.pagamentos.some((p) => p.transacao && p.transacao === this.pixTransacao)) {
      this.pixTransacao = "";
      this.pixValor = 0;
      return;
    }
    const valor = this.pixValor > 0 ? this.pixValor : falta(this.compra);
    const cart = this.banco.carteiraPix();
    const tx = this.pixTransacao;
    this.compra.pagamentos.push({
      forma: this.pixForma,
      codcob: cart ? cart.CODCOB : "PIX",
      descricao: this.pixForma === "carteira" ? "CARTEIRA DIGITAL" : cart ? cart.nome : "PIX",
      valor,
      parcelas: 1,
      autorizacao: st.nsu || "",
      nsu: st.nsu || "",
      transacao: tx,
      processador: st.processador || "",
    });
    this.pixTransacao = "";
    this.pixValor = 0;
  }

  pagarCartao(forma, parcelas, aprovado, motivo, valor) {
    this.exigirCompra();
    if (!this.formaLiberada(forma)) throw regra("Esta forma de pagamento não está liberada neste totem.");
    if (modoLoja(this.cfg)) {
      throw regra("A maquininha do totem ainda não está ligada. Pague com Pix.");
    }
    if (!aprovado) throw regra(motivo || "O pagamento não foi concluído.");
    const cobrado = this.valorDestePagamento(valor);
    const hhmmss = agoraSql().slice(11).replace(/:/g, "");
    this.compra.pagamentos.push({
      forma,
      codcob: "CAR",
      descricao: forma === "debito" ? "DEBITO" : "CREDITO",
      valor: cobrado,
      parcelas: Math.max(1, Number(parcelas) || 1),
      autorizacao: `AUT${hhmmss}`,
      nsu: `NSU${hhmmss}`,
      transacao: "",
      processador: "TOTEM",
    });
    return this.compraJson();
  }

  async finalizar() {
    this.exigirCompra();
    if (!this.compra.itens.length) throw conflito("A venda não tem itens.");
    if (this.cpfObrigatorio() && !this.compra.cpf) throw regra("Informe o CPF na nota para continuar.");
    if (falta(this.compra) > 0) throw conflito(`Falta pagar ${falta(this.compra).toFixed(2)}.`);
    const numero = this.banco.proxNumNota();
    const agora = new Date();
    const token = crypto.randomBytes(4).toString("hex").toUpperCase();
    const cupom = codigoCupom(this.cfg.codFilial, numero, token);
    const fiscal = await this.emitirNfce(numero, agora);

    const gravar = this.banco.db.transaction(() => {
      this.banco.db
        .prepare(
          `INSERT INTO NFSAID (NUMNOTA, SERIE, CODFILIAL, NUMCX, DTSAIDA, CODCLI, CODVEND, CODFUNC, CODCOB, VLTOTAL, CHAVENFCE, QRCODENFCE, SITUACAONFCE, TIPOEMISSAO, PROTOCOLONFCE)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
        )
        .run(
          numero,
          String(this.cfg.numCxFiscal),
          this.cfg.codFilial,
          this.cfg.numCx,
          hoje(),
          this.codCliVenda(),
          this.codVendVenda(),
          this.cfg.codFunc,
          this.compra.pagamentos[0] ? this.compra.pagamentos[0].codcob : "PIX",
          total(this.compra),
          fiscal.chave,
          fiscal.qr,
          fiscal.autorizada ? "100" : "CONT",
          fiscal.autorizada ? "1" : "9",
          fiscal.protocolo
        );
      this.compra.itens.forEach((item, i) => {
        this.banco.db
          .prepare("INSERT INTO SAIDAI (NUMNOTA, SEQ, CODPROD, QT, PVENDA, VLTOTAL) VALUES (?,?,?,?,?,?)")
          .run(numero, i + 1, item.codigo, item.qtd, item.preco, item.total);
        this.banco.db
          .prepare("UPDATE ESTOQUE SET QTESTGER = QTESTGER - ? WHERE CODPROD = ? AND CODFILIAL = ?")
          .run(item.qtd, item.codigo, this.cfg.codFilial);
      });
      for (const pg of this.compra.pagamentos) {
        this.banco.db
          .prepare("INSERT INTO CRECEBER (NUMNOTA, CODCOB, VALOR, NSUTEF, NUMTRANSPAGDIGITAL, NSUPAGDIGITAL) VALUES (?,?,?,?,?,?)")
          .run(numero, pg.codcob, pg.valor, pg.nsu, pg.transacao, pg.nsu);
      }
      this.banco.db
        .prepare("INSERT INTO CUPOM_GAIOLA (CODIGO, NUMNOTA, GAIOLA, TOKEN, USADO, CRIADO) VALUES (?,?,?,?,'N',?)")
        .run(cupom, numero, this.cfg.gaiola, token, agoraSql());
    });
    gravar();
    this.banco.definirParametro("PROXNUMAUX", String(numero + 1));

    const payload = this.payloadVenda(numero, fiscal);
    const id = `venda-${this.cfg.codFilial}-${this.cfg.numCxFiscal}-${numero}`;
    this.banco.enfileirar("venda", id, payload);

    const compra = {
      numero,
      cupomCodigo: cupom,
      gaiola: this.cfg.gaiola,
      total: total(this.compra),
      itens: this.compraJson().itens,
      pagamentos: this.compra.pagamentos,
      chave: fiscal.chave,
      qrcodePngBase64: await qrPngBase64(cupom),
      qrNfce: fiscal.qr,
      loja: this.cfg.lojaNome,
      filial: this.cfg.filialNome,
      quando: agora.toLocaleString("pt-BR"),
      avisoNfce: fiscal.aviso,
    };
    this.ultima = compra;
    this.compra = compraVazia();
    this.pixTransacao = "";
    this.pixValor = 0;
    return compra;
  }

  async emitirNfce(numero, agora) {
    if (!modoLoja(this.cfg)) {
      const aamm = `${String(agora.getFullYear()).slice(-2)}${String(agora.getMonth() + 1).padStart(2, "0")}`;
      const chave = nfce.montarChave(15, aamm, "00000000000000", this.cfg.numCxFiscal, numero, "9", (numero % 99999998) + 1);
      const digest = crypto.createHash("sha256").update(String(numero)).digest("hex");
      const qr = nfce.urlQr(
        "https://www.sefa.pa.gov.br/nfce/consulta",
        chave,
        "2",
        "1",
        "DEMO",
        String(agora.getDate()).padStart(2, "0"),
        total(this.compra),
        digest,
        15
      );
      return { chave, qr, xml: "", autorizada: false, protocolo: "", chaveNormal: "", aviso: "" };
    }
    if (!this.cert) throw regra("O totem não tem o certificado A1 para emitir a NFC-e. Cadastre na rotina 535.");
    const ctx = this.contextoSalvo();
    const emit = emitenteDe(ctx);
    const cfgNf = configNfceDe(ctx, this.cfg.numCxFiscal);
    const cnf = (numero % 99999998) + 1;
    let protocolo = "";
    let chaveNormal = "";
    let aviso = "";
    let emitida = null;
    if (this.api) {
      const normal = nfceXml.emitir(
        emit,
        cfgNf,
        this.compra.itens,
        this.compra.pagamentos,
        this.compra.cpf,
        numero,
        agora,
        this.cert,
        false,
        cnf
      );
      try {
        const r = await this.api.autorizarNfce(normal.xml, this.banco.valoresDoPos(), this.cfg.codFunc);
        if (r.autorizada) {
          protocolo = r.protocolo || "";
          emitida = normal;
        } else if (r.comunicou) {
          throw regra(`NFC-e rejeitada pela SEFAZ (cStat ${r.cStat || 0}): ${r.xMotivo || ""}`);
        } else {
          chaveNormal = normal.chave;
          aviso = "SEFAZ sem resposta: NFC-e em contingência.";
        }
      } catch (e) {
        if (e.mensagem && String(e.mensagem).startsWith("NFC-e rejeitada")) throw e;
        if (e.status === 401) await this.reregistrar();
        chaveNormal = normal.chave;
        aviso = "Sem resposta do servidor ou da SEFAZ: NFC-e em contingência.";
      }
    }
    const nf =
      emitida ||
      nfceXml.emitir(
        emit,
        cfgNf,
        this.compra.itens,
        this.compra.pagamentos,
        this.compra.cpf,
        numero,
        agora,
        this.cert,
        true,
        cnf
      );
    return {
      chave: nf.chave,
      qr: nf.qr,
      xml: nf.xml,
      autorizada: !!protocolo,
      protocolo,
      chaveNormal,
      aviso,
    };
  }

  contextoSalvo() {
    const txt = this.banco.config("contexto");
    if (!txt) throw regra("O totem ainda não tem o contexto fiscal. Faça a carga.");
    return JSON.parse(txt);
  }

  payloadVenda(numero, fiscal) {
    const ultima = this.compra;
    const itens = ultima.itens.map((i) => ({
      codprod: i.codigo,
      codbarra: i.ean,
      qtde: i.qtd,
      preco: i.preco,
      total: i.total,
    }));
    const pags = ultima.pagamentos.map((p) => {
      const o = {
        forma: p.forma,
        codcob: p.codcob,
        valor: p.valor,
        valorEntregue: p.valor,
        troco: 0,
        tef: { nsu: p.nsu, autorizacao: p.autorizacao, parcelas: p.parcelas },
      };
      if (p.forma === "pix" || p.forma === "carteira") {
        o.pix = { nsu: p.nsu, transacao: p.transacao, processador: p.processador };
      }
      return o;
    });
    const prods = ultima.itens.map((i) => i.codigo);
    const cobs = ultima.pagamentos.map((p) => p.codcob);
    const inProd = prods.length ? prods.join(",") : "NULL";
    const inCob = cobs.length ? cobs.map((c) => `'${String(c).replace(/'/g, "''")}'`).join(",") : "''";
    const filial = String(this.cfg.codFilial).replace(/'/g, "''");
    return {
      numNota: numero,
      dataHora: new Date().toISOString().slice(0, 19),
      horaInicio: ultima.horaInicio,
      codCli: this.codCliVenda(),
      codVend: this.codVendVenda(),
      codSup: this.operador && this.operador.codSup > 0 ? this.operador.codSup : 1,
      codPlPag: 1,
      codCob: ultima.pagamentos[0] ? ultima.pagamentos[0].codcob : "PIX",
      numRegiao: this.cfg.numRegiao,
      desconto: 0,
      codFuncLibDesc: 0,
      codFunc: this.cfg.codFunc,
      consumidor: ultima.cpf ? { cpf: ultima.cpf, nome: "CONSUMIDOR FINAL" } : null,
      itens,
      pagamentos: pags,
      nfce: {
        chave: fiscal.chave,
        xml: fiscal.xml,
        qrCode: fiscal.qr,
        tpEmis: fiscal.autorizada ? "1" : "9",
        autorizada: fiscal.autorizada,
        protocolo: fiscal.protocolo,
        chaveNormal: fiscal.chaveNormal,
      },
      cadastros: {
        PRODUTO: this.banco.linhasSql("PRODUTO", `SELECT * FROM PRODUTO WHERE CODPROD IN (${inProd})`),
        EMBALAGEM: this.banco.linhasSql("EMBALAGEM", `SELECT * FROM EMBALAGEM WHERE CODPROD IN (${inProd})`),
        ESTOQUE: this.banco.linhasSql("ESTOQUE", `SELECT * FROM ESTOQUE WHERE CODFILIAL = '${filial}' AND CODPROD IN (${inProd})`),
        TABPR: this.banco.linhasSql("TABPR", `SELECT * FROM TABPR WHERE NUMREGIAO = ${this.cfg.numRegiao} AND CODPROD IN (${inProd})`),
        TRIBUTACAO: this.banco.linhasSql(
          "TRIBUTACAO",
          `SELECT * FROM TRIBUTACAO WHERE CODTRIBUT IN (SELECT CODST FROM TABPR WHERE NUMREGIAO = ${this.cfg.numRegiao} AND CODPROD IN (${inProd}))`
        ),
        COBRANCA: this.banco.linhasSql("COBRANCA", `SELECT * FROM COBRANCA WHERE CODCOB IN (${inCob})`),
        CLIENTE: this.banco.linhasSql("CLIENTE", `SELECT * FROM CLIENTE WHERE CODCLI = ${this.codCliVenda()}`),
        PLANOPAGTO: this.banco.linhasSql("PLANOPAGTO", "SELECT * FROM PLANOPAGTO WHERE CODPLPAG = 1"),
      },
      parametro: this.banco.valoresDoPos(),
    };
  }

  lerGaiola(codigo, gaiola) {
    const { filial, numero, token } = parseCupom(codigo);
    if (filial !== this.cfg.codFilial && filial !== String(this.cfg.codFilial).padStart(2, "0")) {
      throw regra("Cupom de outra filial.");
    }
    const row = this.banco.db.prepare("SELECT GAIOLA, TOKEN, USADO FROM CUPOM_GAIOLA WHERE NUMNOTA = ?").get(numero);
    if (!row) throw naoEncontrado("Cupom não encontrado.");
    if (String(row.TOKEN).toUpperCase() !== token) throw regra("Cupom inválido.");
    if (row.USADO === "S") throw conflito("Este cupom já foi usado. O cupom vale uma vez.");
    if (Number(row.GAIOLA) !== Number(gaiola)) throw regra(`Retire na GAIOLA ${String(row.GAIOLA).padStart(2, "0")}.`);
    this.banco.db.prepare("UPDATE CUPOM_GAIOLA SET USADO = 'S' WHERE NUMNOTA = ?").run(numero);
    return { ok: true, gaiola: Number(row.GAIOLA), mensagem: "Cupom válido: gaiola abre." };
  }

  snapshotConfig() {
    return {
      urlApi: this.cfg.urlApi,
      serial: this.cfg.serial,
      chaveRegistro: this.cfg.chaveRegistro,
      conexao: this.cfg.conexao,
      numCx: this.cfg.numCx,
      numCxFiscal: this.cfg.numCxFiscal,
      codFilial: this.cfg.codFilial,
    };
  }

  restaurarConfig(snap) {
    Object.assign(this.cfg, snap);
  }

  aplicarQr(qr, serial) {
    if (serial) this.cfg.serial = String(serial).trim().toUpperCase();
    if (!String(this.cfg.serial || "").trim()) throw regra("Informe o serial do totem.");
    this.cfg.urlApi = qr.url;
    this.cfg.conexao = qr.conexao;
    this.cfg.chaveRegistro = qr.chave;
    this.cfg.numCx = qr.numCx;
    this.cfg.numCxFiscal = qr.numCxFiscal;
    this.cfg.codFilial = qr.codFilial;
  }

  async aplicarConexao(texto, serial) {
    if (!modoLoja(this.cfg)) throw regra("A configuração pelo QR vale no modo loja.");
    if (this.compra.aberta && (this.compra.itens || []).length) {
      throw conflito("Existe uma venda iniciada. Finalize ou cancele a venda antes de ler o QR.");
    }
    if (!this.precisaConfigurar()) this.exigirAtendente();
    const qr = parseQr(texto);
    if (!qr || !qr.conexao) {
      throw regra("QR inválido. Gere de novo em http://IP:9000/setup (connection string pdv2030://conectar?…).");
    }
    const antes = this.snapshotConfig();
    this.aplicarQr(qr, serial);
    this.cargaOk = false;
    this.api = null;
    try {
      const carga = await this.prepararLoja();
      salvarLocais(this.cfg);
      return {
        ok: true,
        caixa: { numcx: this.cfg.numCx, numcxfiscal: this.cfg.numCxFiscal, codfilial: this.cfg.codFilial, serial: this.cfg.serial },
        cargaOk: !!this.cargaOk,
        carga,
      };
    } catch (e) {
      if (this.api) salvarLocais(this.cfg);
      else this.restaurarConfig(antes);
      this.avisoCarga = e.mensagem || e.message;
      throw e;
    }
  }

  async prepararLoja() {
    if (!modoLoja(this.cfg)) {
      this.cargaOk = true;
      return { modo: "demo" };
    }
    if (this.precisaConfigurar()) {
      this.avisoCarga = "Leia o QR do caixa gerado em /setup da API da loja.";
      return { cargaOk: false, precisaConfigurar: true };
    }
    if (this.preparando) return { cargaOk: this.cargaOk, preparando: true };
    if (this.cargaOk && this.api && this.servidorOk) return { cargaOk: true, jaPronto: true };
    this.preparando = true;
    try {
      return await this.prepararLojaInterno();
    } finally {
      this.preparando = false;
    }
  }

  corpoRegistro() {
    const qr = parseQr(this.cfg.conexao);
    if (!qr) return { serial: this.cfg.serial, chave: this.cfg.chaveRegistro };
    return {
      serial: this.cfg.serial,
      chave: qr.chave,
      numcx: qr.numCx,
      numcxfiscal: qr.numCxFiscal,
      codfilial: qr.codFilial,
      url: qr.url,
      sig: qr.sig,
      conexao: qr.conexao,
    };
  }

  async escolherBaseApi() {
    const qr = parseQr(this.cfg.conexao);
    const bases = basesParaTentar(qr ? qr.url : this.cfg.urlApi, this.cfg.urlApi);
    let ultimo = null;
    for (const base of bases) {
      try {
        const api = new ApiLoja(base);
        await api.status(3000);
        this.cfg.urlApi = base;
        return api;
      } catch (e) {
        ultimo = e;
      }
    }
    throw ultimo || new ErroTotem(503, "Sem conexão com o servidor da loja. Confira o Wi-Fi.");
  }

  async prepararLojaInterno() {
    let api;
    try {
      api = await this.escolherBaseApi();
      this.servidorOk = true;
    } catch (e) {
      this.servidorOk = false;
      this.avisoCarga = e.mensagem || e.message;
      throw e;
    }
    const reg = await api.registrar(this.corpoRegistro());
    this.banco.salvarConfig("token", api.token);
    if (reg.caixa) {
      if (reg.caixa.numcx) this.cfg.numCx = Number(reg.caixa.numcx);
      if (reg.caixa.numcxfiscal) this.cfg.numCxFiscal = Number(reg.caixa.numcxfiscal);
      if (reg.caixa.codfilial) this.cfg.codFilial = String(reg.caixa.codfilial);
    }
    this.api = api;
    this.hub.ligar(this.cfg.urlApi, api.token);
    const carga = await this.executarCarga(false, []);
    if (this.cfg.senha) {
      try {
        this.login(this.cfg.codFunc, this.cfg.senha);
      } catch (e) {
        this.avisoCarga = e.mensagem || e.message;
      }
    }
    return carga;
  }

  abrirCaixa() {
    this.banco.garantirColunaParametro("CODFUNC");
    this.banco.garantirColunaParametro("DTINICIO");
    this.banco.definirParametro("CODFUNC", String(this.cfg.codFunc));
    this.banco.definirParametro("DTINICIO", agoraSql());
    const id = `abertura-${crypto.randomUUID()}`;
    this.banco.enfileirar("abertura", id, { codFunc: this.cfg.codFunc });
  }

  async reregistrar() {
    console.warn("Token vencido: registrando o totem de novo.");
    this.cargaOk = false;
    await this.prepararLoja();
  }

  async executarCarga(completa, flags) {
    if (!this.api) throw regra("Registre o totem no servidor da loja antes da carga.");
    const parametro = this.banco.valoresDoPos();
    const plano = await this.api.cargaPlano(parametro, completa, flags || []);
    const etapas = plano.etapas || [];
    const linhas = {};
    for (const e of etapas) {
      const tabela = e.tabela || "";
      const id = e.id || "";
      const substituir = e.modo === "substituir";
      const destino = substituir ? `${tabela}__NOVA` : tabela;
      if (substituir) this.banco.db.exec(`DROP TABLE IF EXISTS "${destino}"`);
      let pagina = 0;
      let totalLinhas = 0;
      for (;;) {
        const r = await this.api.cargaPagina(id, pagina, this.banco.valoresDoPos());
        const colunas = r.colunas || [];
        if (pagina === 0) this.banco.garantirColunas(destino, colunas);
        const nomes = colunas.map((c) => c.nome);
        for (const linha of r.linhas || []) {
          this.banco.inserirLinha(destino, nomes, linha);
          totalLinhas += 1;
        }
        if (r.fim !== false || !(r.linhas || []).length) break;
        pagina += 1;
      }
      if (substituir) {
        this.banco.db.exec(`DROP TABLE IF EXISTS "${tabela}"`);
        this.banco.db.exec(`ALTER TABLE "${destino}" RENAME TO "${tabela}"`);
      }
      linhas[tabela] = totalLinhas;
    }
    if (plano.confirmar && plano.confirmar.length) {
      const conf = await this.api.cargaConfirmar(plano.confirmar, this.banco.valoresDoPos());
      for (const c of ["ULTIMAATUCLI", "ULTIMAATUPROD", "ULTIMAATUPRECO", "DATAHORAULTIMACARGA"]) {
        if (conf[c] != null) this.banco.definirParametro(c, String(conf[c]));
      }
    }
    const ctx = await this.api.contexto();
    for (const t of ctx.estrutura || []) {
      if (t.tabela) this.banco.garantirColunas(t.tabela, t.colunas || []);
    }
    if (ctx.parametro) {
      for (const [k, v] of Object.entries(ctx.parametro)) {
        if (COLUNAS_DO_POS.some((c) => c.toUpperCase() === k.toUpperCase())) continue;
        this.banco.garantirColunaParametro(k);
        if (v == null) continue;
        this.banco.definirParametro(k, typeof v === "string" ? v : String(v));
      }
    }
    if (ctx.nfce) {
      const pfx = ctx.nfce.pfxBase64 || "";
      const senha = ctx.nfce.senhaPfx || "";
      if (pfx && pfx !== "null") {
        try {
          this.cert = certificado.abrir(pfx, senha);
        } catch (e) {
          this.avisoCarga = e.mensagem || e.message;
          console.warn("Certificado A1:", this.avisoCarga);
        }
      } else {
        console.warn("A rotina 535 não tem certificado A1: o totem não consegue emitir NFC-e.");
      }
    }
    if (ctx.caixa) {
      if (ctx.caixa.cancelarItem) {
        this.banco.garantirColunaParametro("CANCELARITEM");
        this.banco.definirParametro("CANCELARITEM", String(ctx.caixa.cancelarItem));
      }
      if (ctx.caixa.cancelarVenda) {
        this.banco.garantirColunaParametro("CANCELARVENDA");
        this.banco.definirParametro("CANCELARVENDA", String(ctx.caixa.cancelarVenda));
      }
      if (ctx.caixa.consumidorFinal) {
        this.banco.garantirColunaParametro("CONSUMIDORFINAL");
        this.banco.definirParametro("CONSUMIDORFINAL", String(ctx.caixa.consumidorFinal));
      }
      if (ctx.caixa.codVendedor != null) {
        this.banco.garantirColunaParametro("CODVENDEDOR");
        this.banco.definirParametro("CODVENDEDOR", String(ctx.caixa.codVendedor));
      }
    }
    if (ctx.caixa && ctx.caixa.numregiao) this.cfg.numRegiao = Number(ctx.caixa.numregiao);
    if (ctx.caixa && ctx.caixa.proxNumNotaSugerido > this.banco.proxNumNota()) {
      this.banco.definirParametro("PROXNUMAUX", String(ctx.caixa.proxNumNotaSugerido));
    }
    if (ctx.emitente && ctx.emitente.nome) this.cfg.lojaNome = ctx.emitente.nome;
    const ctxLimpo = JSON.parse(JSON.stringify(ctx));
    if (ctxLimpo.nfce) {
      delete ctxLimpo.nfce.pfxBase64;
      delete ctxLimpo.nfce.senhaPfx;
    }
    this.banco.salvarConfig("contexto", JSON.stringify(ctxLimpo));
    const n = this.banco.existeTabela("PRODUTO") ? this.banco.db.prepare("SELECT COUNT(*) AS n FROM PRODUTO").get().n : 0;
    this.cargaOk = n > 0;
    this.servidorOk = true;
    this.avisoCarga = "";
    return {
      linhas,
      pendente: !!plano.pendente,
      limiteRegistros: Number(plano.limiteRegistros || 0),
      cargaOk: this.cargaOk,
      pixHabilitado: ctx.caixa && ctx.caixa.pixHabilitado,
    };
  }

  async sincronizar() {
    if (!this.api) return { enviados: 0, pendentes: this.banco.qtdePendentes(), mensagem: "Sem servidor." };
    let enviados = 0;
    for (;;) {
      const lote = this.banco.eventosPendentes(20);
      if (!lote.length) break;
      const eventos = lote.map((e) => e.payload);
      let r;
      try {
        r = await this.api.syncEventos(eventos);
      } catch (e) {
        if (e.status === 401) {
          await this.reregistrar();
          r = await this.api.syncEventos(eventos);
        } else throw e;
      }
      const res = r.resultados || [];
      let parou = false;
      for (let i = 0; i < res.length; i++) {
        const x = res[i];
        const ev = lote[i];
        if (!ev) break;
        if (x.ok) {
          this.banco.marcarEvento(ev.seq, "OK", x.mensagem || "", x);
          if (ev.tipo === "venda") this.marcarNota(ev.payload, x);
          enviados += 1;
        } else {
          this.banco.marcarEvento(ev.seq, x.tentarDepois ? "PENDENTE" : "ERRO", x.mensagem || "", x);
          parou = true;
          break;
        }
      }
      if (parou || res.length < lote.length) break;
    }
    return { enviados, pendentes: this.banco.qtdePendentes() };
  }

  marcarNota(payload, resposta) {
    const num = Number(payload.numNota || 0);
    if (num <= 0) return;
    const nf = (resposta && resposta.nfce) || {};
    try {
      this.banco.db
        .prepare(
          `UPDATE NFSAID SET SITUACAONFCE = CASE WHEN ? = 1 THEN '100' ELSE SITUACAONFCE END,
                  PROTOCOLONFCE = CASE WHEN ? <> '' THEN ? ELSE PROTOCOLONFCE END
           WHERE NUMNOTA = ?`
        )
        .run(nf.autorizada ? 1 : 0, nf.protocolo || "", nf.protocolo || "", num);
    } catch (_) {}
  }

  exigirCompra() {
    if (!this.compra.aberta) throw conflito("Não há venda em andamento. Abra uma venda primeiro.");
  }
}

module.exports = { Totem, hashSenha };
