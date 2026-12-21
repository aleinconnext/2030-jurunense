const fs = require("fs");
const path = require("path");

function padrao() {
  return {
    porta: 9100,
    modo: "demo",
    urlApi: "http://127.0.0.1:9000",
    serial: "TOTEM-01",
    chaveRegistro: "",
    conexao: "",
    numCx: 804,
    numCxFiscal: 804,
    codFilial: "8",
    numRegiao: 1,
    codFunc: 50,
    senha: "",
    gaiola: 1,
    filialNome: "Matriz",
    lojaNome: "Jurunense Homecenter",
    ociosoSegundos: 60,
    avisoSegundos: 15,
    pixTimeoutSegundos: 120,
    listarCarteiraDigital: false,
    tela: 2,
    telaCheia: true,
    pasta: __dirname,
    pastaDados: __dirname,
  };
}

function pastaDadosDe(cfg) {
  return (cfg && (cfg.pastaDados || cfg.pasta)) || __dirname;
}

function parseIni(texto) {
  const mapa = {};
  let secao = "";
  for (const linha of texto.split(/\r?\n/)) {
    const l = linha.trim();
    if (!l || l.startsWith(";") || l.startsWith("#")) continue;
    if (l.startsWith("[") && l.endsWith("]")) {
      secao = l.slice(1, -1).trim();
      continue;
    }
    const i = l.indexOf("=");
    if (i > 0) mapa[`${secao}\0${l.slice(0, i).trim()}`] = l.slice(i + 1).trim();
  }
  return mapa;
}

function ler(mapa, secao, chave, padraoValor) {
  const v = mapa[`${secao}\0${chave}`];
  return v == null || v === "" ? padraoValor : v;
}

function carregar(pasta, pastaDados) {
  const cfg = padrao();
  cfg.pasta = pasta;
  cfg.pastaDados = pastaDados || pasta;
  const arquivo = path.join(cfg.pastaDados, "autosservico.ini");
  if (!fs.existsSync(arquivo)) return cfg;
  const mapa = parseIni(fs.readFileSync(arquivo, "utf8"));
  cfg.porta = Number(ler(mapa, "Servidor", "Porta", cfg.porta)) || cfg.porta;
  cfg.modo = ler(mapa, "Servidor", "Modo", cfg.modo);
  cfg.urlApi = ler(mapa, "Api", "Url", cfg.urlApi);
  cfg.serial = ler(mapa, "Api", "Serial", cfg.serial).toUpperCase();
  cfg.chaveRegistro = ler(mapa, "Api", "ChaveRegistro", cfg.chaveRegistro);
  cfg.conexao = ler(mapa, "Api", "Conexao", cfg.conexao);
  cfg.numCx = Number(ler(mapa, "Caixa", "NumCx", cfg.numCx));
  cfg.numCxFiscal = Number(ler(mapa, "Caixa", "NumCxFiscal", cfg.numCxFiscal));
  cfg.codFilial = ler(mapa, "Caixa", "CodFilial", cfg.codFilial);
  cfg.numRegiao = Number(ler(mapa, "Caixa", "NumRegiao", cfg.numRegiao));
  cfg.codFunc = Number(ler(mapa, "Caixa", "CodFunc", cfg.codFunc));
  cfg.senha = ler(mapa, "Caixa", "Senha", cfg.senha);
  cfg.gaiola = Number(ler(mapa, "Caixa", "Gaiola", cfg.gaiola));
  cfg.filialNome = ler(mapa, "Caixa", "FilialNome", cfg.filialNome);
  cfg.lojaNome = ler(mapa, "Caixa", "LojaNome", cfg.lojaNome);
  cfg.ociosoSegundos = Number(ler(mapa, "Totem", "OciosoSegundos", cfg.ociosoSegundos));
  cfg.avisoSegundos = Number(ler(mapa, "Totem", "AvisoSegundos", cfg.avisoSegundos));
  cfg.pixTimeoutSegundos = Number(ler(mapa, "Totem", "PixTimeoutSegundos", cfg.pixTimeoutSegundos));
  const carteira = String(ler(mapa, "Totem", "ListarCarteiraDigital", cfg.listarCarteiraDigital ? "S" : "N")).toUpperCase();
  cfg.listarCarteiraDigital = ["S", "SIM", "1", "TRUE"].includes(carteira);
  cfg.tela = Number(ler(mapa, "Totem", "Tela", cfg.tela)) || 2;
  const cheia = String(ler(mapa, "Totem", "TelaCheia", "S")).toUpperCase();
  cfg.telaCheia = !["N", "NAO", "0", "FALSE"].includes(cheia);
  return cfg;
}

function modoLoja(cfg) {
  return String(cfg.modo).toLowerCase() === "loja";
}

function caminhoBanco(cfg) {
  return path.join(pastaDadosDe(cfg), "dados", "pdv2030.db");
}

function caminhoRenderer(cfg) {
  return path.join(cfg.pasta, "renderer");
}

function salvarLocais(cfg) {
  const arquivo = path.join(pastaDadosDe(cfg), "autosservico.ini");
  let senha = cfg.senha || "";
  if (fs.existsSync(arquivo)) {
    const mapa = parseIni(fs.readFileSync(arquivo, "utf8"));
    const atual = ler(mapa, "Caixa", "Senha", "");
    if (atual) senha = atual;
  }
  const linhas = [
    "; Arquivo local do totem. Não versionar.",
    "",
    "[Servidor]",
    `Porta=${cfg.porta}`,
    `Modo=${cfg.modo}`,
    "",
    "[Api]",
    `Url=${cfg.urlApi}`,
    `Serial=${cfg.serial}`,
    `ChaveRegistro=${cfg.chaveRegistro || ""}`,
    `Conexao=${cfg.conexao || ""}`,
    "",
    "[Caixa]",
    `NumCx=${cfg.numCx}`,
    `NumCxFiscal=${cfg.numCxFiscal}`,
    `CodFilial=${cfg.codFilial}`,
    `NumRegiao=${cfg.numRegiao}`,
    `CodFunc=${cfg.codFunc}`,
    `Senha=${senha}`,
    `Gaiola=${cfg.gaiola}`,
    `FilialNome=${cfg.filialNome}`,
    `LojaNome=${cfg.lojaNome}`,
    "",
    "[Totem]",
    `OciosoSegundos=${cfg.ociosoSegundos}`,
    `AvisoSegundos=${cfg.avisoSegundos}`,
    `PixTimeoutSegundos=${cfg.pixTimeoutSegundos}`,
    `ListarCarteiraDigital=${cfg.listarCarteiraDigital ? "S" : "N"}`,
    `Tela=${cfg.tela}`,
    `TelaCheia=${cfg.telaCheia ? "S" : "N"}`,
    "",
  ];
  fs.writeFileSync(arquivo, linhas.join("\n"), "utf8");
}

module.exports = { carregar, modoLoja, caminhoBanco, caminhoRenderer, salvarLocais, pastaDadosDe };
