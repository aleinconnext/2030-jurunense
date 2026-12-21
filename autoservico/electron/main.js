const fs = require("fs");
const path = require("path");
const { app, BrowserWindow, screen } = require("electron");
const { carregar, modoLoja, caminhoBanco } = require("./src/config");
const { Totem } = require("./src/totem");
const { criarServidor, ouvir } = require("./src/servidor");

const pastaPrograma = __dirname;

function pastaDados() {
  if (app.isPackaged) return path.dirname(process.execPath);
  return pastaPrograma;
}

let janela = null;
let totem = null;
let servidor = null;
let timerSync = null;

function copiarBancoAntigo(cfg) {
  const destino = caminhoBanco(cfg);
  if (fs.existsSync(destino)) return;
  const antigo = path.join(pastaPrograma, "..", "dados", "pdv2030.db");
  if (fs.existsSync(antigo)) {
    fs.mkdirSync(path.dirname(destino), { recursive: true });
    fs.copyFileSync(antigo, destino);
  }
}

function monitoresOrdenados() {
  return screen.getAllDisplays().slice().sort((a, b) => a.bounds.x - b.bounds.x || a.bounds.y - b.bounds.y);
}

function telaAlvo(cfg) {
  const lista = monitoresOrdenados();
  lista.forEach((m, i) => {
    console.log(`Monitor ${i + 1}: ${m.bounds.width}x${m.bounds.height} em ${m.bounds.x},${m.bounds.y}`);
  });
  const indice = Math.max(1, cfg.tela) - 1;
  return lista[indice] || lista.find((m) => m.bounds.height > m.bounds.width) || screen.getPrimaryDisplay();
}

async function abrirJanela(cfg, url) {
  const monitor = telaAlvo(cfg);
  const { x, y, width, height } = monitor.bounds;
  const layout = width > height ? "horizontal" : "vertical";
  console.log(`Totem na tela ${cfg.tela} (${width}x${height} em ${x},${y}) layout=${layout}`);
  janela = new BrowserWindow({
    x,
    y,
    width,
    height,
    fullscreen: cfg.telaCheia,
    kiosk: cfg.telaCheia,
    frame: !cfg.telaCheia,
    autoHideMenuBar: true,
    alwaysOnTop: cfg.telaCheia,
    backgroundColor: "#131d52",
    title: "PDV 2030 Jurunense - Autosserviço",
    webPreferences: { sandbox: true, contextIsolation: true },
  });
  janela.setBounds({ x, y, width, height });
  if (cfg.telaCheia) {
    janela.setMenuBarVisibility(false);
    janela.setKiosk(true);
    janela.setFullScreen(true);
  }
  await janela.loadURL(`${url}?layout=${layout}`);
}

async function iniciar() {
  const dados = pastaDados();
  fs.mkdirSync(path.join(dados, "dados"), { recursive: true });
  const cfg = carregar(pastaPrograma, dados);
  copiarBancoAntigo(cfg);
  totem = new Totem(cfg);
  const { app: http } = criarServidor(totem);
  servidor = await ouvir(http, cfg.porta);
  const url = `http://127.0.0.1:${cfg.porta}/`;
  console.log(`Autosserviço Jurunense em ${url}  modo=${cfg.modo}`);

  if (modoLoja(cfg)) {
    const tentarCarga = () => {
      if (totem.precisaConfigurar() || totem.cargaOk || totem.preparando) return;
      totem.prepararLoja().catch((e) => console.warn("Carga inicial:", e.mensagem || e.message));
    };
    tentarCarga();
    timerSync = setInterval(() => {
      tentarCarga();
      totem.sincronizar().catch((e) => console.warn("Sincronização:", e.mensagem || e.message));
    }, 8000);
  }

  await abrirJanela(cfg, url);
}

app.whenReady().then(iniciar).catch((e) => {
  console.error(e);
  app.quit();
});

app.on("window-all-closed", () => {
  if (timerSync) clearInterval(timerSync);
  if (totem) totem.hub.desligar();
  if (servidor) servidor.close();
  if (totem) totem.banco.close();
  app.quit();
});
