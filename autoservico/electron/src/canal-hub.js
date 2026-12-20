const WebSocket = require("ws");

function urlWs(base) {
  const b = String(base || "").replace(/\/+$/, "");
  if (b.startsWith("https://")) return `wss://${b.slice(8)}/ws`;
  if (b.startsWith("http://")) return `ws://${b.slice(7)}/ws`;
  return `ws://${b}/ws`;
}

class AvisosHub {
  constructor() {
    this.avisos = new Map();
    this.acompanharTx = "";
    this.acompanharForma = "";
    this.ligado = false;
    this.ws = null;
    this.timer = null;
    this.base = "";
    this.token = "";
    this.querLigado = false;
  }

  acompanhar(transacao, forma) {
    this.acompanharTx = transacao;
    this.acompanharForma = forma;
    this.avisos.delete(transacao);
    this.enviarAcompanhar();
  }

  parar() {
    this.acompanharTx = "";
    this.acompanharForma = "";
  }

  aviso(transacao) {
    return this.avisos.get(transacao) || null;
  }

  ligar(base, token) {
    this.base = base;
    this.token = token || "";
    this.querLigado = true;
    this.abrir();
  }

  atualizarToken(token) {
    this.token = token || "";
    if (this.querLigado && this.token) this.abrir();
  }

  desligar() {
    this.querLigado = false;
    clearTimeout(this.timer);
    if (this.ws) {
      try {
        this.ws.close();
      } catch (_) {}
    }
    this.ws = null;
    this.ligado = false;
  }

  pedido() {
    if (!this.acompanharTx) return null;
    return JSON.stringify({ acao: "acompanhar", transacao: this.acompanharTx, forma: this.acompanharForma });
  }

  enviarAcompanhar() {
    const p = this.pedido();
    if (p && this.ws && this.ws.readyState === WebSocket.OPEN) this.ws.send(p);
  }

  abrir() {
    if (!this.querLigado || !this.token) return;
    if (this.ws && (this.ws.readyState === WebSocket.OPEN || this.ws.readyState === WebSocket.CONNECTING)) return;
    const ws = new WebSocket(urlWs(this.base), { headers: { Authorization: `Bearer ${this.token}` } });
    this.ws = ws;
    ws.on("open", () => {
      this.ligado = true;
      this.enviarAcompanhar();
    });
    ws.on("message", (dados) => {
      try {
        const msg = JSON.parse(String(dados));
        if (msg.tipo === "pagamento" && msg.transacao) this.avisos.set(String(msg.transacao), msg);
      } catch (_) {}
    });
    ws.on("close", () => {
      this.ligado = false;
      if (this.querLigado) this.timer = setTimeout(() => this.abrir(), 3000);
    });
    ws.on("error", () => {
      try {
        ws.close();
      } catch (_) {}
    });
  }
}

module.exports = { AvisosHub };
