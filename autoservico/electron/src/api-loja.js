const { ErroTotem } = require("./erro");

class ApiLoja {
  constructor(base) {
    this.base = String(base || "").replace(/\/+$/, "");
    this.token = "";
  }

  async status(tempoMs) {
    return this.chamar("GET", "/status", null, tempoMs || false);
  }

  async registrar(corpo) {
    const r = await this.chamar("POST", "/dispositivo/registro", corpo, false);
    if (r && r.token) this.token = r.token;
    return r;
  }

  contexto() {
    return this.chamar("GET", "/contexto", null, false);
  }

  cargaPlano(parametro, completa, flags) {
    const corpo = { parametro, completa: !!completa, origem: "totem" };
    if (!completa && flags && flags.length) corpo.flags = flags;
    return this.chamar("POST", "/carga/plano", corpo, true);
  }

  cargaPagina(etapa, pagina, parametro) {
    return this.chamar("POST", "/carga/pagina", { etapa, pagina, tamanho: 3000, parametro, origem: "totem" }, true);
  }

  cargaConfirmar(flags, parametro) {
    return this.chamar("POST", "/carga/confirmar", { flags, parametro }, true);
  }

  criarPix(valor, codFunc, nomeCarteira) {
    return this.chamar("POST", "/pix/cobrancas", { valor, codFunc, nomeCarteira }, "hub");
  }

  statusPix(transacao) {
    return this.chamar("GET", `/pix/cobrancas/${transacao}`, null, "hub");
  }

  autorizarNfce(xml, parametro, codFunc) {
    return this.chamar("POST", "/nfce/autorizar", { xml, parametro, codFunc }, "hub");
  }

  syncEventos(eventos) {
    return this.chamar("POST", "/sync/eventos", { eventos }, true);
  }

  async chamar(metodo, caminho, corpo, lento) {
    const url = `${this.base}${caminho}`;
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), typeof lento === "number" ? lento : lento === true ? 1800000 : lento === "hub" ? 60000 : 20000);
    const headers = { Accept: "application/json" };
    if (this.token) headers.Authorization = `Bearer ${this.token}`;
    if (corpo != null) headers["Content-Type"] = "application/json";
    let resp;
    try {
      resp = await fetch(url, {
        method: metodo,
        headers,
        body: corpo != null ? JSON.stringify(corpo) : undefined,
        signal: ctrl.signal,
      });
    } catch (_) {
      throw new ErroTotem(503, "Sem conexão com o servidor da loja. Confira o Wi-Fi.");
    } finally {
      clearTimeout(timer);
    }
    const texto = await resp.text();
    let valor = {};
    if (texto.trim()) {
      try {
        valor = JSON.parse(texto);
      } catch (_) {
        valor = { erro: texto };
      }
    }
    if (resp.status >= 400) {
      throw new ErroTotem(resp.status, valor.erro || "Erro no servidor da loja.");
    }
    return valor;
  }
}

module.exports = { ApiLoja };
