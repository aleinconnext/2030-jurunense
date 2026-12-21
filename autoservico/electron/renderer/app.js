const $ = (s, el = document) => el.querySelector(s);
const estado = {
  tela: "inicio",
  dados: null,
  compra: { itens: [], total: 0 },
  ultimo: null,
  aviso: "",
  pix: null,
  cartao: null,
  cupom: null,
  problema: null,
  dialogo: null,
  ocioso: null,
  poll: null,
  parcelas: 1,
  valorPagamento: "",
  login: { matricula: "", senha: "", erro: "" },
  config: { serial: "", conexao: "", erro: "", ocupado: false },
  caixa: { matricula: "", senha: "", erro: "", vista: "login", grupos: gruposPadrao() },
  supervisor: { matricula: "", senha: "", erro: "", acao: null },
  espera: "",
  lendo: false,
};

const filaLeitura = [];
let lendoFila = false;
let falhasPix = 0;

async function api(metodo, caminho, corpo, esperaMs) {
  const ctrl = new AbortController();
  const limite = esperaMs || 25000;
  const timer = setTimeout(() => ctrl.abort(), limite);
  let r;
  try {
    r = await fetch(caminho, {
      method: metodo,
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: corpo ? JSON.stringify(corpo) : undefined,
      signal: ctrl.signal,
    });
  } catch (e) {
    if (e && e.name === "AbortError") {
      throw new Error("O totem demorou para responder. Tente de novo ou chame o atendente.");
    }
    throw new Error("O totem não conseguiu falar com o sistema. Chame o atendente.");
  } finally {
    clearTimeout(timer);
  }
  const t = await r.text();
  let j = {};
  try {
    j = t ? JSON.parse(t) : {};
  } catch (_) {
    throw new Error("O totem recebeu uma resposta inválida. Chame o atendente.");
  }
  if (!r.ok) throw new Error(j.erro || "Erro no totem.");
  return j;
}

const MSG_SEGUNDO_TOQUE = "Não precisa tocar de novo. Aguarde.";
let toqueLivreEm = 0;
let telaDesenhada = "";
let dialogoDesenhado = false;
let esperaDesenhada = "";
let timerAvisoToque = 0;

function esperaHtml() {
  if (!estado.espera) return "";
  return `<div class="espera" role="status" aria-live="assertive" aria-busy="true">
    <div class="giro" aria-hidden="true"></div>
    <p>${esc(estado.espera)}</p>
    <small id="espera-dica">Toque uma vez só e aguarde.</small>
  </div>`;
}

function avisoToqueHtml() {
  return `<div class="aviso-toque" id="aviso-toque" role="status" aria-live="polite" hidden></div>`;
}

function alvoInterativo(el) {
  return !!(el && el.closest && el.closest("button, input, textarea, a, label"));
}

function ocupadoParaToque() {
  return !!(estado.espera || estado.lendo || Date.now() < toqueLivreEm);
}

function mostrarSegundoToque() {
  if (estado.espera) {
    const small = document.querySelector("#espera-dica");
    if (small) {
      small.textContent = MSG_SEGUNDO_TOQUE;
      small.classList.add("destaque");
    }
    return;
  }
  if (estado.lendo) {
    const dica = document.querySelector("#dica-leitor");
    if (dica) dica.textContent = MSG_SEGUNDO_TOQUE;
  }
  const aviso = document.querySelector("#aviso-toque");
  if (!aviso) return;
  const pagamento = estado.tela === "pix" || estado.tela === "cartao";
  aviso.textContent = pagamento
    ? "Não precisa tocar de novo. O pagamento é conferido sozinho."
    : MSG_SEGUNDO_TOQUE;
  aviso.hidden = false;
  clearTimeout(timerAvisoToque);
  timerAvisoToque = setTimeout(() => {
    aviso.hidden = true;
  }, 2400);
}

function noToqueTela(e) {
  if (ocupadoParaToque()) {
    e.preventDefault();
    e.stopPropagation();
    mostrarSegundoToque();
    if (estado.tela === "compras" || estado.tela === "pagar") armarOcioso();
    return;
  }
  if (e.type === "pointerdown" && (estado.tela === "pix" || estado.tela === "cartao") && !alvoInterativo(e.target)) {
    mostrarSegundoToque();
  }
}

async function comEspera(texto, fn) {
  if (estado.espera) {
    mostrarSegundoToque();
    return undefined;
  }
  estado.espera = texto;
  desenhar();
  try {
    return await fn();
  } finally {
    if (estado.espera === texto) estado.espera = "";
  }
}

function dinheiro(v) {
  return (v || 0).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

function gruposPadrao() {
  return { cliente: true, produto: false, preco: false, empregado: false, planoForma: false, fiscal: false, completa: false };
}

function linhaCarga(id, texto, marcado) {
  return `<label class="linha-carga"><input type="checkbox" data-grupo="${id}" ${marcado ? "checked" : ""} /> ${texto}</label>`;
}

function esc(v) {
  return String(v || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/"/g, "&quot;");
}

function fator() {
  return 1;
}

function precisaLogin() {
  return estado.dados && estado.dados.modo === "loja" && estado.dados.cargaOk && !estado.dados.logado;
}

function sessaoDoOperadorPerdida(mensagem) {
  const t = String(mensagem || "");
  return t.includes("login do operador") || t.includes("Não há operador logado");
}

function sessaoDoAtendentePerdida(mensagem) {
  return String(mensagem || "").includes("Chame o atendente");
}

async function recuperarSessao(mensagem) {
  if (!sessaoDoOperadorPerdida(mensagem) && !sessaoDoAtendentePerdida(mensagem)) return false;
  estado.dialogo = null;
  try {
    await carregar();
  } catch (_) {}
  if (!estado.dados || !estado.dados.logado || sessaoDoOperadorPerdida(mensagem)) {
    estado.tela = "login";
    estado.login.erro = "Faça o login do operador para abrir o caixa.";
    estado.caixa = { matricula: "", senha: "", erro: "", vista: "login", grupos: gruposPadrao() };
  } else {
    estado.tela = "caixa";
    estado.caixa.vista = "login";
    estado.caixa.erro = "Entre no caixa com a matrícula e a senha do atendente.";
  }
  desenhar();
  return true;
}

async function carregar() {
  const antes = estado.dados;
  const telaAntes = estado.tela;
  estado.dados = await api("GET", "/totem/estado");
  estado.compra = estado.dados.compra;
  if (estado.dados.precisaConfigurar) estado.tela = "configurar";
  else if (precisaLogin() && estado.tela !== "login" && estado.tela !== "caixa") estado.tela = "login";
  else if (estado.dados.modo === "loja" && !estado.dados.cargaOk && estado.tela !== "configurar") estado.tela = "login";
  if (estado.dados.logado && (estado.tela === "login" || estado.tela === "configurar")) estado.tela = "inicio";
  if (!estado.dados.logado && estado.tela === "caixa") {
    estado.tela = "login";
    estado.dialogo = null;
    estado.caixa.vista = "login";
  }
  if (!estado.dados.precisaConfigurar && estado.tela === "configurar" && estado.dados.cargaOk) {
    estado.tela = estado.dados.logado ? "inicio" : "login";
  }
  const digitando =
    (telaAntes === "login" || telaAntes === "configurar") &&
    (estado.tela === "login" || estado.tela === "configurar") &&
    antes &&
    antes.cargaOk === estado.dados.cargaOk &&
    antes.precisaConfigurar === estado.dados.precisaConfigurar &&
    !estado.dados.logado;
  if (!digitando) desenhar();
  if (estado.dados.modo === "loja" && (estado.dados.precisaConfigurar || !estado.dados.cargaOk || !estado.dados.logado)) {
    setTimeout(() => carregar().catch(() => {}), 2000);
  }
}

async function vigiarCaixa() {
  try {
    if (estado.tela === "caixa" || (estado.dados && estado.dados.logado)) {
      const atual = await api("GET", "/totem/estado");
      const perdeuOperador = !atual.logado && ((estado.dados && estado.dados.logado) || estado.tela === "caixa");
      const perdeuAtendente = estado.tela === "caixa" && estado.dados && estado.dados.atendente && !atual.atendente;
      estado.dados = atual;
      estado.compra = atual.compra;
      if (perdeuOperador) {
        estado.dialogo = null;
        estado.tela = "login";
        estado.login.erro = "A sessão do operador foi encerrada. Entre de novo.";
        estado.caixa = { matricula: "", senha: "", erro: "", vista: "login", grupos: gruposPadrao() };
        desenhar();
      } else if (perdeuAtendente) {
        estado.dialogo = null;
        estado.caixa.vista = "login";
        estado.caixa.erro = "Entre no caixa com a matrícula e a senha do atendente.";
        desenhar();
      }
    }
  } catch (_) {}
  setTimeout(() => vigiarCaixa().catch(() => {}), 3000);
}

function cabecalho() {
  const d = estado.dados || { loja: { nome: "Jurunense Homecenter", filial: "Matriz" } };
  return `<header>
    <div class="marca">
      <img src="/assets/logo.png?v=2" alt="Jurunense" />
      <span>${d.loja.nome} · ${d.loja.filial}</span>
    </div>
    <div class="acoes">
      ${d.logado ? `<button class="btn-sec letra" id="caixa">Caixa</button>` : ""}
      <button class="btn-sec letra" id="atendente">Chamar atendente</button>
    </div>
  </header>`;
}

function etapas(fase) {
  const nomes = ["Escanear", "Pagar", "Cupom", "Retirar"];
  const atual = fase === "compras" ? 0 : fase === "pagar" || fase === "pix" || fase === "cartao" || fase === "problema" ? 1 : fase === "cupom" ? 2 : 3;
  return `<nav class="etapas" aria-label="Etapas da compra">${nomes
    .map((n, i) => `<span class="${i < atual ? "feita" : i === atual ? "atual" : ""}"><i>${i < atual ? "✓" : i + 1}</i>${n}</span>`)
    .join("")}</nav>`;
}

function telaLogin() {
  const carga = estado.dados && estado.dados.cargaOk;
  const aviso = (estado.dados && estado.dados.avisoCarga) || estado.login.erro;
  return `<main class="login">
    <h1>Abertura do caixa</h1>
    <p>${carga ? "Informe a matrícula e a senha do operador." : "Carregando os dados da loja…"}</p>
    ${aviso ? `<p class="aviso">${aviso}</p>` : ""}
    <label for="matricula">Matrícula</label>
    <input id="matricula" inputmode="numeric" value="${estado.login.matricula}" ${carga ? "" : "disabled"} />
    <label for="senha">Senha</label>
    <input id="senha" type="password" value="${estado.login.senha}" ${carga ? "" : "disabled"} />
    <button class="btn" id="entrar" ${carga ? "" : "disabled"}>${carga ? "Entrar" : "Carregando…"}</button>
  </main>`;
}

function telaConfigurar() {
  const serial = estado.config.serial || (estado.dados && estado.dados.caixa && estado.dados.caixa.serial) || "";
  const aviso = estado.config.erro || (estado.dados && estado.dados.avisoCarga) || "";
  return `<main class="login">
    <h1>Configurar o caixa</h1>
    <p class="passos-config">1. Abra o painel da loja em <b>/setup</b>.<br/>2. Entre com o usuário do WinThor.<br/>3. Libere o caixa deste totem e mostre o QR.<br/>4. Passe o QR no leitor ou cole o texto abaixo.</p>
    ${aviso ? `<p class="aviso">${esc(aviso)}</p>` : ""}
    <label for="cfg-serial">Serial do totem</label>
    <input id="cfg-serial" value="${esc(serial)}" ${estado.config.ocupado ? "disabled" : ""} />
    <label for="cfg-conexao">Connection string do QR</label>
    <textarea id="cfg-conexao" spellcheck="false" placeholder="pdv2030://conectar?url=…&amp;sig=…" ${estado.config.ocupado ? "disabled" : ""}>${esc(estado.config.conexao)}</textarea>
    <button class="btn" id="cfg-registrar" ${estado.config.ocupado ? "disabled" : ""}>${estado.config.ocupado ? "Registrando…" : "Registrar"}</button>
  </main>`;
}

function telaInicio() {
  const formas = (estado.dados && estado.dados.formas) || [];
  const carga = !estado.dados || estado.dados.cargaOk;
  const logado = !estado.dados || estado.dados.logado;
  return `<main class="inicio">
    <h1>Compre rápido,<br/>sem fila.</h1>
    <p>Escaneie os produtos, pague e retire na gaiola.</p>
    ${
      !formas.length
        ? `<p class="aviso">Este totem está sem formas de pagamento liberadas. Fale com um atendente.</p>`
        : `<button class="btn" id="comecar" ${carga && logado ? "" : "disabled"}>${carga && logado ? "Toque para começar" : "Carregando…"}</button>`
    }
    <ol class="passos">
      <li>1  Escaneie os produtos</li>
      <li>2  Pague na tela</li>
      <li>3  Pegue o cupom e retire na gaiola</li>
    </ol>
  </main>`;
}

function telaScan() {
  const itens = estado.compra.itens || [];
  const total = estado.compra.total || 0;
  return `${etapas("compras")}<main class="scan">
    <section class="leitor" aria-label="Leitor de código de barras">
      <div class="alvo" aria-hidden="true"><b>#</b><s></s></div>
      <h1>${estado.lendo ? "Lendo o produto…" : itens.length ? "Passe o próximo produto" : "Passe o primeiro produto no leitor"}</h1>
      <p id="dica-leitor">${estado.lendo ? "Aguarde a confirmação do item no carrinho." : "Aponte o código de barras para a luz vermelha do leitor. Quando terminar, toque em <b>Finalizar compra</b>."}</p>
      ${
        estado.ultimo
          ? `<div class="ultimo"><div><small>Item adicionado</small><strong>${estado.ultimo.descricao}</strong></div><em>${dinheiro(estado.ultimo.preco)}</em></div>`
          : `<div style="min-height:88px"></div>`
      }
    </section>
    <aside class="carrinho" aria-label="Seu carrinho">
      <h2>Seu carrinho <span class="badge">${itens.reduce((s, i) => s + i.qtd, 0)}</span></h2>
      ${estado.aviso ? `<p class="aviso">${estado.aviso}</p>` : ""}
      <ul class="lista">
        ${
          !itens.length
            ? `<li class="vazio">Seu carrinho está vazio.<br/>Passe os produtos no leitor.</li>`
            : itens
                .map((i) => {
                  const loja = estado.dados && estado.dados.modo === "loja";
                  return `<li>
                    <div class="item-topo"><span>${i.descricao}</span>${loja ? "" : `<button data-rem="${i.codigo}" aria-label="Remover ${i.descricao}">✕</button>`}</div>
                    <div class="qtd"><div>
                      ${loja ? "" : `<button data-menos="${i.codigo}" aria-label="Menos um ${i.descricao}">−</button>`}
                      <span>${i.qtd}</span>
                      <button data-mais="${i.codigo}" aria-label="Mais um ${i.descricao}">+</button>
                    </div><b>${dinheiro(i.total)}</b></div>
                  </li>`;
                })
                .join("")
        }
      </ul>
      <div class="total"><span>Total</span><b>${dinheiro(total)}</b></div>
      <div class="acoes-carrinho">
        <button class="btn btn-azul" id="finalizar" ${itens.length ? "" : "disabled"}>Finalizar compra</button>
        ${
          estado.dados && estado.dados.modo === "loja"
            ? `<button class="btn-sec" id="cancelar" style="color:#131d52;border-color:#c9cde0">Chamar atendente para cancelar</button>`
            : `<button class="btn-sec" id="cancelar" style="color:#131d52;border-color:#c9cde0">Cancelar compra</button>`
        }
      </div>
    </aside>
  </main>`;
}

function faltaDaCompra() {
  return Number((estado.compra && estado.compra.falta) != null ? estado.compra.falta : estado.compra.total) || 0;
}

function valorDigitado() {
  const campo = $("#valor-pagar");
  const bruto = campo ? campo.value : estado.valorPagamento;
  const texto = String(bruto || "").trim();
  if (!texto) return faltaDaCompra();
  const n = texto.includes(",") ? Number(texto.replace(/\./g, "").replace(",", ".")) : Number(texto);
  return Number.isFinite(n) ? Math.round(n * 100) / 100 : NaN;
}

function telaPagar() {
  const formas = (estado.dados && estado.dados.formas) || [];
  const cpf = estado.compra.cpf || "";
  const pags = (estado.compra && estado.compra.pagamentos) || [];
  const falta = faltaDaCompra();
  const valorTela = estado.valorPagamento || falta.toFixed(2).replace(".", ",");
  return `${etapas("pagar")}<main class="pagar">
    <div class="pagar-dados">
    ${pags.length ? "" : `<button class="btn-sec" id="voltar-scan" style="align-self:flex-start">Voltar</button>`}
    <h1>Como você quer pagar?</h1>
    <div class="resumo-pagar">
      <p>Total: ${dinheiro(estado.compra.total)}</p>
      ${pags.map((p) => `<p>${esc(p.descricao || p.forma)}: ${dinheiro(p.valor)}</p>`).join("")}
      <p><b>Falta pagar: ${dinheiro(falta)}</b></p>
    </div>
    <div class="cpf-nota">
      <label for="valor-pagar">Valor deste pagamento</label>
      <div class="linha-cpf">
        <input id="valor-pagar" inputmode="decimal" value="${esc(valorTela)}" />
      </div>
    </div>
    <div class="cpf-nota">
      <label for="cpf">${estado.dados && estado.dados.cpfObrigatorio ? "CPF na nota (obrigatório)" : "CPF na nota (opcional)"}</label>
      <div class="linha-cpf">
        <input id="cpf" inputmode="numeric" maxlength="14" placeholder="000.000.000-00" value="${cpf}" />
        <button class="btn-sec" id="gravar-cpf">Informar</button>
        ${estado.dados && estado.dados.cpfObrigatorio ? "" : `<button class="btn-sec" id="sem-cpf">Não informar</button>`}
      </div>
      ${estado.aviso ? `<p class="aviso">${estado.aviso}</p>` : ""}
    </div>
    </div>
    <div class="formas">
      ${formas.map((f) => `<button data-forma="${f.id}" data-tipo="${f.tipo}">${f.rotulo}</button>`).join("")}
    </div>
  </main>`;
}

function telaPix() {
  const p = estado.pix || {};
  return `${etapas("pagar")}<main class="pix">
    <h1>Pague com Pix</h1>
    <p>Abra o aplicativo do seu banco, escaneie o QR Code e confirme o valor de ${dinheiro(p.valor || faltaDaCompra())}.</p>
    ${p.qrcodePngBase64 ? `<img alt="QR Code Pix" src="data:image/png;base64,${p.qrcodePngBase64}" />` : ""}
    <p class="vivo" id="pix-status">Aguardando a confirmação do pagamento<span class="pontos" aria-hidden="true"></span></p>
    <p class="dica-toque">A confirmação é automática. Não precisa tocar na tela.</p>
    <button class="btn-sec" id="outra-forma">Cancelar e escolher outra forma</button>
  </main>`;
}

function telaCartao() {
  return `${etapas("pagar")}<main class="pix">
    <h1>${estado.cartao === "debito" ? "Cartão de débito" : "Crédito parcelado"}</h1>
    <p>Siga as instruções da maquininha</p>
    <p class="vivo">Aguardando a aprovação<span class="pontos" aria-hidden="true"></span></p>
    <p class="dica-toque">A aprovação é automática. Não precisa tocar na tela.</p>
    <button class="btn-sec" id="outra-forma">Cancelar e escolher outra forma</button>
  </main>`;
}

function telaCupom() {
  const c = estado.cupom || {};
  const linhas = (c.itens || []).map((i) => `${i.qtd} x ${i.descricao}  ${dinheiro(i.total)}`).join("\n");
  return `${etapas("cupom")}<main class="cupom">
    <p class="selo">Pagamento confirmado</p>
    <h1>Pegue o seu cupom</h1>
    <pre class="papel">${c.loja || ""}\nCUPOM ${c.cupomCodigo || ""}\n${c.quando || ""}\n\n${linhas}\n\nTOTAL ${dinheiro(c.total)}\nRETIRE NA GAIOLA ${String(c.gaiola || 1).padStart(2, "0")}</pre>
    ${c.qrcodePngBase64 ? `<img class="cupom-qr" alt="QR do cupom" src="data:image/png;base64,${c.qrcodePngBase64}" />` : ""}
    <button class="btn" id="ir-retirar">Já peguei o cupom</button>
  </main>`;
}

function telaRetirar() {
  const c = estado.cupom || {};
  return `${etapas("retirar")}<main class="retirar">
    <p class="selo">Pagamento confirmado</p>
    <h1>Retire seus produtos na</h1>
    <p class="gaiola">GAIOLA ${String(c.gaiola || 1).padStart(2, "0")}</p>
    <p>A porta está aberta. Depois de retirar tudo, feche a porta.</p>
    <p>Pegue também o seu cupom impresso.</p>
    <button class="btn" id="fechei">Já retirei e fechei a porta</button>
  </main>`;
}

function telaObrigado() {
  return `<main class="inicio">
    <h1>Obrigado pela compra!</h1>
    <p>Volte sempre.</p>
    <button class="btn" id="nova">Nova compra</button>
  </main>`;
}

function telaProblema() {
  const p = estado.problema || {};
  const titulos = {
    pagamento: "O pagamento não foi concluído",
    impressora: "Não conseguimos imprimir o cupom",
    gaiola: "A gaiola não abriu",
    venda: "Não conseguimos finalizar a compra",
    formas: "Pagamento indisponível",
  };
  return `${etapas("problema")}<main class="problema">
    <h1>${titulos[p.tipo] || "Pagamento indisponível"}</h1>
    <p>${p.msg || ""}</p>
    ${p.tipo === "impressora" || p.tipo === "gaiola" ? `<p class="aviso">Seu pagamento foi confirmado. Você não paga de novo${estado.cupom ? ` (compra ${estado.cupom.numero})` : ""}.</p>` : ""}
    ${p.tipo === "venda" ? `<p>Se o valor saiu da sua conta, chame o atendente: ele confere o pagamento.</p>` : ""}
    <div class="acoes-carrinho" style="width:min(420px,100%)">
      ${p.tipo === "pagamento" ? `<button class="btn" id="tentar">Tentar de novo</button><button class="btn-sec" id="outra-forma">Escolher outra forma</button>` : ""}
      ${p.tipo === "impressora" ? `<button class="btn" id="reimprimir">Tentar imprimir de novo</button><button class="btn-sec" id="cupom-tela">Usar o cupom na tela</button>` : ""}
      ${p.tipo === "gaiola" ? `<button class="btn" id="abrir-gaiola">Tentar abrir de novo</button>` : ""}
      ${p.tipo === "venda" ? `<button class="btn-sec" id="voltar-scan">Voltar ao carrinho</button>` : ""}
      <button class="btn-sec" id="atendente2">Chamar atendente</button>
    </div>
  </main>`;
}

function telaCaixa() {
  const vista = estado.caixa.vista;
  if (!estado.dados || !estado.dados.atendente || vista === "login") {
    return `<main class="login">
      <h1>Login do caixa</h1>
      <p>O cliente não cancela sozinho. Informe a matrícula e a senha do atendente.</p>
      ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
      <label for="cx-matricula">Matrícula</label>
      <input id="cx-matricula" inputmode="numeric" value="${estado.caixa.matricula}" />
      <label for="cx-senha">Senha</label>
      <input id="cx-senha" type="password" value="${estado.caixa.senha}" />
      <button class="btn" id="cx-entrar">Entrar no caixa</button>
      <button class="btn-sec" id="cx-voltar">Voltar ao cliente</button>
    </main>`;
  }
  if (vista === "params") {
    const p = (estado.dados && estado.dados.parametros) || {};
    return `<main class="caixa-menu">
      <h1>Parâmetros</h1>
      <p>Os parâmetros do WinThor vêm da carga e ficam só para consulta. O totem pode ajustar o tempo de tela, o Pix e a gaiola.</p>
      <ul class="params">
        <li><span>CANCELARITEM</span><b>${p.cancelarItem}</b></li>
        <li><span>CANCELARVENDA</span><b>${p.cancelarVenda}</b></li>
        <li><span>CONTROLARABERTURACX</span><b>${p.controlarAberturaCx}</b></li>
        <li><span>CONSUMIDORFINAL</span><b>${p.consumidorFinal}</b></li>
        <li><span>CODVENDEDOR</span><b>${p.codVendedor || "operador"}</b></li>
        <li><span>SOLICITACPFCNPJECF</span><b>${p.solicitaCpfCnpj}</b></li>
        <li><span>UTILIZAPAYMENTHUB</span><b>${p.utilizaPaymentHub}</b></li>
        <li><span>TIPOIMP</span><b>${p.tipoImp}</b></li>
        <li><span>Última carga</span><b>${(estado.dados && estado.dados.ultimaCarga) || "—"}</b></li>
      </ul>
      <label for="p-ocioso">Ocioso (segundos)</label>
      <input id="p-ocioso" inputmode="numeric" value="${p.ociosoSegundos || 60}" />
      <label for="p-aviso">Aviso (segundos)</label>
      <input id="p-aviso" inputmode="numeric" value="${p.avisoSegundos || 15}" />
      <label for="p-pix">Tempo do Pix (segundos)</label>
      <input id="p-pix" inputmode="numeric" value="${p.pixTimeoutSegundos || 120}" />
      <label for="p-gaiola">Gaiola</label>
      <input id="p-gaiola" inputmode="numeric" value="${p.gaiola || 1}" />
      <label class="linha-carga"><input type="checkbox" id="p-carteira" ${p.listarCarteiraDigital === "S" ? "checked" : ""} /> Listar Carteira digital</label>
      ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
      <button class="btn" id="p-salvar">Salvar parâmetros do totem</button>
      <button class="btn-sec" id="cx-menu">Voltar ao menu</button>
    </main>`;
  }
  if (vista === "item") {
    const itens = (estado.compra && estado.compra.itens) || [];
    return `<main class="caixa-menu">
      <h1>Cancelar item</h1>
      <p>${(estado.dados.parametros && estado.dados.parametros.cancelarItem) === "S" ? "O WinThor libera o cancelamento do item neste caixa." : "O WinThor pede a senha do supervisor para cancelar o item."}</p>
      ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
      <ul class="lista clara">
        ${itens.map((i) => `<li><div class="item-topo"><span>${i.qtd} x ${i.descricao}</span><button data-cx-rem="${i.codigo}">Cancelar</button></div></li>`).join("") || `<li class="vazio">Não há item na venda.</li>`}
      </ul>
      <button class="btn-sec" id="cx-menu">Voltar ao menu</button>
    </main>`;
  }
  if (vista === "carga") {
    const g = estado.caixa.grupos || gruposPadrao();
    return `<main class="caixa-menu carga-tela">
      <h1>Carga de dados</h1>
      <p>Marque o que atualizar e toque em Atualizar. Cliente entra desde a última carga; produto e preço recarregam o cadastro marcado.</p>
      ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
      <div class="grupos-carga">
        ${linhaCarga("cliente", "Clientes", g.cliente)}
        ${linhaCarga("produto", "Produtos", g.produto)}
        ${linhaCarga("preco", "Preços e estoque", g.preco)}
        ${linhaCarga("empregado", "Empregados", g.empregado)}
        ${linhaCarga("planoForma", "Planos e formas de pagamento", g.planoForma)}
        ${linhaCarga("fiscal", "Fiscal (tributação, setor, CFO)", g.fiscal)}
        ${linhaCarga("completa", "Carga completa", g.completa)}
      </div>
      <div class="acoes-carga">
        <button class="btn" id="cx-carga-atualizar">Atualizar</button>
        <button class="btn-sec" id="cx-menu">Voltar ao menu</button>
      </div>
    </main>`;
  }
  if (vista === "logout") {
    return `<main class="login">
      <h1>Sair do caixa</h1>
      <p>Informe a senha do operador para fechar a sessão.</p>
      ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
      <label for="cx-senha">Senha</label>
      <input id="cx-senha" type="password" value="${estado.caixa.senha}" />
      <button class="btn" id="cx-logout">Sair</button>
      <button class="btn-sec" id="cx-menu">Voltar ao menu</button>
    </main>`;
  }
  const itens = (estado.compra && estado.compra.itens) || [];
  return `<main class="caixa-menu">
    <h1>Menu do caixa</h1>
    <p>Atendente: ${estado.dados.atendente.nome} (${estado.dados.atendente.matricula})</p>
    ${estado.caixa.erro ? `<p class="aviso">${estado.caixa.erro}</p>` : ""}
    <div class="coluna">
      <button class="btn" id="cx-carga">Carga do dia</button>
      <button class="btn" id="cx-carga-seletiva">Carga seletiva</button>
      <button class="btn" id="cx-params">Parâmetros</button>
      <button class="btn" id="cx-qr">Ler QR do caixa</button>
      <button class="btn" id="cx-item" ${itens.length ? "" : "disabled"}>Cancelar item</button>
      <button class="btn" id="cx-venda" ${itens.length ? "" : "disabled"}>Cancelar venda</button>
      <button class="btn-sec" id="cx-sair">Sair (logout)</button>
      <button class="btn-sec" id="cx-voltar">Voltar ao cliente</button>
    </div>
  </main>`;
}

function dialogoHtml() {
  if (!estado.dialogo) return "";
  const d = estado.dialogo;
  return `<div class="dialogo" role="dialog" aria-modal="true" aria-label="${d.titulo}">
    <div class="caixa"><h2>${esc(d.titulo)}</h2><p>${esc(d.texto)}</p><div class="coluna">${d.botoes}</div></div>
  </div>`;
}

function desenhar() {
  const root = $("#root");
  let corpo = "";
  if (estado.tela === "configurar") corpo = telaConfigurar();
  else if (estado.tela === "login") corpo = telaLogin();
  else if (estado.tela === "inicio") corpo = telaInicio();
  else if (estado.tela === "compras") corpo = telaScan();
  else if (estado.tela === "pagar") corpo = telaPagar();
  else if (estado.tela === "pix") corpo = telaPix();
  else if (estado.tela === "cartao") corpo = telaCartao();
  else if (estado.tela === "cupom") corpo = telaCupom();
  else if (estado.tela === "retirar") corpo = telaRetirar();
  else if (estado.tela === "obrigado") corpo = telaObrigado();
  else if (estado.tela === "problema") corpo = telaProblema();
  else if (estado.tela === "caixa") corpo = telaCaixa();
  root.innerHTML = `<div class="tela"><div class="faixa-azul"></div><div class="faixa-vermelha"></div>${cabecalho()}${corpo}${dialogoHtml()}${esperaHtml()}${avisoToqueHtml()}</div>`;
  const mudouInteracao =
    (telaDesenhada && telaDesenhada !== estado.tela) ||
    dialogoDesenhado !== !!estado.dialogo ||
    (!esperaDesenhada && !!estado.espera);
  telaDesenhada = estado.tela;
  dialogoDesenhado = !!estado.dialogo;
  esperaDesenhada = estado.espera;
  if (mudouInteracao) toqueLivreEm = Date.now() + 450;
  ligar();
  ajustar();
}

function ligar() {
  $("#atendente")?.addEventListener("click", chamar);
  $("#atendente2")?.addEventListener("click", chamar);
  $("#caixa")?.addEventListener("click", abrirCaixaUi);
  $("#cx-entrar")?.addEventListener("click", entrarCaixa);
  $("#cx-senha")?.addEventListener("keydown", (e) => {
    if (e.key === "Enter") {
      if (estado.caixa.vista === "logout") sairOperador();
      else entrarCaixa();
    }
  });
  $("#cx-voltar")?.addEventListener("click", voltarCliente);
  $("#cx-menu")?.addEventListener("click", () => {
    estado.caixa.vista = "menu";
    estado.caixa.erro = "";
    desenhar();
  });
  $("#cx-carga")?.addEventListener("click", () => fazerCarga(false));
  $("#cx-carga-seletiva")?.addEventListener("click", abrirCargaSeletiva);
  $("#cx-carga-atualizar")?.addEventListener("click", atualizarCargaSeletiva);
  $("#dlg-grupos")?.addEventListener("click", () => {
    estado.dialogo = null;
    abrirCargaSeletiva();
  });
  $("#dlg-fechar")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
  $("#ok-espera")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
  $("#sup-ok")?.addEventListener("click", () => {
    const acao = estado.supervisor && estado.supervisor.acao;
    if (!acao) return;
    executarCancelamento(acao.tipo, acao.codigo, { matricula: Number($("#sup-mat").value), senha: $("#sup-senha").value });
  });
  $("#sup-nao")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
  document.querySelectorAll("[data-parc]").forEach((b) =>
    b.addEventListener("click", () => {
      estado.parcelas = Number(b.dataset.parc);
      estado.dialogo = null;
      escolherForma("credito", "cartao");
    })
  );
  $("#continuar")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
    armarOcioso();
  });
  $("#chamar-ocioso")?.addEventListener("click", chamar);
  document.querySelectorAll("[data-grupo]").forEach((el) => {
    el.addEventListener("change", () => marcarGrupo(el.dataset.grupo, el.checked));
  });
  $("#cx-params")?.addEventListener("click", () => {
    estado.caixa.vista = "params";
    estado.caixa.erro = "";
    desenhar();
  });
  $("#p-salvar")?.addEventListener("click", salvarParams);
  $("#cx-item")?.addEventListener("click", () => {
    estado.caixa.vista = "item";
    estado.caixa.erro = "";
    desenhar();
  });
  $("#cx-venda")?.addEventListener("click", () => pedirCancelamento("venda"));
  $("#cx-sair")?.addEventListener("click", () => {
    estado.caixa.vista = "logout";
    estado.caixa.senha = "";
    estado.caixa.erro = "";
    desenhar();
  });
  $("#cx-logout")?.addEventListener("click", sairOperador);
  document.querySelectorAll("[data-cx-rem]").forEach((b) => b.addEventListener("click", () => pedirCancelamento("item", b.dataset.cxRem)));
  $("#comecar")?.addEventListener("click", async () => {
    if (estado.espera) {
      mostrarSegundoToque();
      return;
    }
    try {
      await comEspera("Abrindo a compra…", async () => {
        estado.compra = await api("POST", "/compra/iniciar");
        estado.tela = "compras";
        estado.aviso = "";
      });
    } catch (e) {
      estado.dialogo = {
        titulo: "Não foi possível começar",
        texto: e.message,
        botoes: `<button class="btn" id="dlg-fechar">Voltar</button>`,
      };
    }
    desenhar();
    if (estado.tela === "compras") armarOcioso();
  });
  $("#finalizar")?.addEventListener("click", () => {
    if (estado.espera || estado.lendo) {
      mostrarSegundoToque();
      return;
    }
    estado.tela = "pagar";
    desenhar();
  });
  $("#cancelar")?.addEventListener("click", () => {
    if (estado.espera || estado.lendo) {
      mostrarSegundoToque();
      return;
    }
    if (estado.dados && estado.dados.modo === "loja") return chamar();
    if (!(estado.compra.itens || []).length) return voltarInicio();
    estado.dialogo = {
      titulo: "Cancelar compra",
      texto: "Os itens voltam para a prateleira e a tela inicial aparece de novo.",
      botoes: `<button class="btn" id="nao-cancela">Não, continuar comprando</button><button class="btn-sec" id="sim-cancela">Sim, cancelar</button>`,
    };
    desenhar();
  });
  $("#nao-cancela")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
  $("#sim-cancela")?.addEventListener("click", voltarInicio);
  $("#voltar-scan")?.addEventListener("click", () => {
    if (((estado.compra && estado.compra.pagamentos) || []).length) {
      estado.aviso = "A venda já tem pagamento. Escolha a forma para o valor que falta.";
      estado.tela = "pagar";
      desenhar();
      return;
    }
    estado.tela = "compras";
    desenhar();
  });
  $("#valor-pagar")?.addEventListener("input", () => {
    estado.valorPagamento = $("#valor-pagar").value;
  });
  $("#gravar-cpf")?.addEventListener("click", async () => {
    if (estado.espera) {
      mostrarSegundoToque();
      return;
    }
    const cpf = $("#cpf").value;
    try {
      await comEspera("Conferindo o CPF…", async () => {
        estado.compra = await api("PUT", "/compra/cpf", { cpf });
        estado.aviso = estado.compra.cpf ? "CPF informado na nota." : "";
      });
    } catch (e) {
      estado.aviso = e.message;
    }
    desenhar();
  });
  $("#sem-cpf")?.addEventListener("click", async () => {
    if (estado.espera) {
      mostrarSegundoToque();
      return;
    }
    try {
      await comEspera("Seguindo sem CPF…", async () => {
        estado.compra = await api("PUT", "/compra/cpf", { cpf: "" });
        estado.aviso = "";
      });
    } catch (e) {
      estado.aviso = e.message;
    }
    desenhar();
  });
  document.querySelectorAll("[data-forma]").forEach((b) => b.addEventListener("click", () => escolherForma(b.dataset.forma, b.dataset.tipo)));
  document.querySelectorAll("[data-mais]").forEach((b) => b.addEventListener("click", () => mudar(b.dataset.mais, 1)));
  document.querySelectorAll("[data-menos]").forEach((b) => b.addEventListener("click", () => mudar(b.dataset.menos, -1)));
  document.querySelectorAll("[data-rem]").forEach((b) => b.addEventListener("click", () => remover(b.dataset.rem)));
  $("#outra-forma")?.addEventListener("click", async () => {
    if (estado.espera) {
      mostrarSegundoToque();
      return;
    }
    pararPoll();
    try {
      await comEspera("Cancelando o Pix…", async () => {
        try {
          estado.compra = await api("POST", "/compra/pix/cancelar", {});
        } catch (_) {}
        estado.pix = null;
        estado.tela = "pagar";
      });
    } catch (_) {}
    desenhar();
  });
  $("#ir-retirar")?.addEventListener("click", abrirGaiola);
  $("#fechei")?.addEventListener("click", () => {
    estado.tela = "obrigado";
    desenhar();
    setTimeout(voltarInicio, 8000 * fator());
  });
  $("#nova")?.addEventListener("click", voltarInicio);
  $("#tentar")?.addEventListener("click", () => escolherForma(estado.pix?.forma || "pix", "qr"));
  $("#reimprimir")?.addEventListener("click", imprimir);
  $("#cupom-tela")?.addEventListener("click", () => {
    estado.tela = "retirar";
    desenhar();
  });
  $("#abrir-gaiola")?.addEventListener("click", abrirGaiola);
  $("#matricula")?.addEventListener("input", (e) => {
    estado.login.matricula = e.target.value;
  });
  $("#senha")?.addEventListener("input", (e) => {
    estado.login.senha = e.target.value;
  });
  $("#entrar")?.addEventListener("click", entrar);
  $("#senha")?.addEventListener("keydown", (e) => {
    if (e.key === "Enter") entrar();
  });
  $("#matricula")?.addEventListener("keydown", (e) => {
    if (e.key === "Enter") $("#senha")?.focus();
  });
  $("#cfg-serial")?.addEventListener("input", (e) => {
    estado.config.serial = e.target.value;
  });
  $("#cfg-conexao")?.addEventListener("input", (e) => {
    estado.config.conexao = e.target.value;
  });
  $("#cfg-conexao")?.addEventListener("keydown", (e) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      registrarQr();
    }
  });
  $("#cfg-registrar")?.addEventListener("click", registrarQr);
  $("#cx-qr")?.addEventListener("click", () => {
    estado.config = { serial: (estado.dados && estado.dados.caixa && estado.dados.caixa.serial) || "", conexao: "", erro: "", ocupado: false };
    estado.tela = "configurar";
    desenhar();
  });
}

async function registrarQr() {
  estado.config.serial = $("#cfg-serial") ? $("#cfg-serial").value : estado.config.serial;
  estado.config.conexao = $("#cfg-conexao") ? $("#cfg-conexao").value : estado.config.conexao;
  estado.config.ocupado = true;
  estado.config.erro = "";
  desenhar();
  try {
    await api("POST", "/totem/configurar", { conexao: estado.config.conexao, serial: estado.config.serial });
    estado.config = { serial: "", conexao: "", erro: "", ocupado: false };
    await carregar();
  } catch (e) {
    estado.config.ocupado = false;
    estado.config.erro = e.message;
    estado.tela = "configurar";
    desenhar();
  }
}

async function chamar() {
  if (estado.espera) {
    mostrarSegundoToque();
    return;
  }
  try {
    await comEspera("Chamando o atendente…", async () => {
      await api("POST", "/totem/atendente");
      estado.dialogo = { titulo: "Atendente a caminho", texto: "Ok, vou esperar.", botoes: `<button class="btn" id="ok-espera">Ok, vou esperar</button>` };
    });
  } catch (e) {
    estado.dialogo = {
      titulo: "Não foi possível chamar",
      texto: e.message,
      botoes: `<button class="btn" id="dlg-fechar">Voltar</button>`,
    };
  }
  desenhar();
}

async function ler(codigo) {
  if (estado.tela !== "compras" || estado.espera) return;
  const atual = String(codigo || "").trim();
  if (!atual) return;
  filaLeitura.push(atual);
  if (lendoFila) return;
  lendoFila = true;
  estado.lendo = true;
  desenhar();
  try {
    while (filaLeitura.length) {
      const codigoAtual = filaLeitura.shift();
      estado.lendo = true;
      const titulo = document.querySelector(".leitor h1");
      if (titulo) titulo.textContent = "Lendo o produto…";
      try {
        const r = await api("POST", "/compra/item", { codigo: codigoAtual, qtd: 1 });
        estado.compra = r.compra;
        estado.ultimo = r.ultimo;
        estado.aviso = "";
      } catch (e) {
        estado.aviso = e.message;
      }
      estado.lendo = filaLeitura.length > 0;
      desenhar();
    }
  } finally {
    lendoFila = false;
    estado.lendo = false;
  }
}

async function mudar(codigo, delta) {
  if (estado.espera || estado.lendo) {
    mostrarSegundoToque();
    return;
  }
  try {
    await comEspera("Atualizando o carrinho…", async () => {
      estado.compra = await api("PUT", `/compra/item/${codigo}`, { delta });
      estado.aviso = "";
    });
  } catch (e) {
    estado.aviso = e.message;
  }
  desenhar();
}

async function remover(codigo) {
  if (estado.espera || estado.lendo) {
    mostrarSegundoToque();
    return;
  }
  try {
    await comEspera("Atualizando o carrinho…", async () => {
      estado.compra = await api("DELETE", `/compra/item/${codigo}`);
    });
  } catch (e) {
    estado.aviso = e.message;
  }
  desenhar();
}

function abrirCaixaUi() {
  estado.tela = "caixa";
  estado.caixa = {
    matricula: "",
    senha: "",
    erro: "",
    vista: estado.dados && estado.dados.atendente ? "menu" : "login",
  };
  desenhar();
}

async function entrarCaixa() {
  estado.caixa.matricula = $("#cx-matricula") ? $("#cx-matricula").value : estado.caixa.matricula;
  estado.caixa.senha = $("#cx-senha") ? $("#cx-senha").value : estado.caixa.senha;
  try {
    await api("POST", "/totem/caixa/login", { matricula: Number(estado.caixa.matricula), senha: estado.caixa.senha });
    estado.caixa = { matricula: "", senha: "", erro: "", vista: "menu" };
    await carregar();
    estado.tela = "caixa";
    desenhar();
  } catch (e) {
    if (await recuperarSessao(e.message)) return;
    estado.caixa.erro = e.message;
    desenhar();
  }
}

async function voltarCliente() {
  try {
    await api("POST", "/totem/caixa/sair");
  } catch (_) {}
  estado.caixa = { matricula: "", senha: "", erro: "", vista: "login" };
  estado.tela = estado.compra && estado.compra.aberta ? "compras" : "inicio";
  await carregar();
}

function abrirCargaSeletiva() {
  estado.caixa.vista = "carga";
  estado.caixa.erro = "";
  estado.caixa.grupos = gruposPadrao();
  desenhar();
}

function gruposDaTela() {
  const g = { cliente: false, produto: false, preco: false, empregado: false, planoForma: false, fiscal: false, completa: false };
  const caixas = document.querySelectorAll("[data-grupo]");
  if (!caixas.length) return estado.caixa.grupos || gruposPadrao();
  caixas.forEach((el) => {
    g[el.dataset.grupo] = !!el.checked;
  });
  if (g.completa) {
    g.cliente = true;
    g.produto = true;
    g.preco = true;
    g.empregado = true;
    g.planoForma = true;
    g.fiscal = true;
  }
  estado.caixa.grupos = g;
  return g;
}

function marcarGrupo(nome, marcado) {
  const g = estado.caixa.grupos || gruposPadrao();
  g[nome] = !!marcado;
  if (nome === "completa" && marcado) {
    g.cliente = true;
    g.produto = true;
    g.preco = true;
    g.empregado = true;
    g.planoForma = true;
    g.fiscal = true;
    estado.caixa.grupos = g;
    desenhar();
    return;
  }
  if (nome !== "completa" && !marcado) g.completa = false;
  estado.caixa.grupos = g;
  if (nome !== "completa") {
    const completa = document.querySelector('[data-grupo="completa"]');
    if (completa) completa.checked = !!g.completa;
  }
}

function nomeTabela(nome) {
  return (
    {
      CLIENTE: "Clientes",
      PRODUTO: "Produtos",
      TABPR: "Preços",
      ESTOQUE: "Estoque",
      EMBALAGEM: "Embalagens",
      PCTABTRIB: "Tributação por UF",
      EMPREGADO: "Empregados",
      PLANOPAGTO: "Planos de pagamento",
      COBRANCA: "Formas de pagamento",
      TRIBUTACAO: "Tributação",
    }[nome] || nome
  );
}

function resumoCarga(r) {
  const linhas = (r && r.linhas) || {};
  const nomes = Object.keys(linhas);
  if (!nomes.length) return "Carga concluída. Nenhuma tabela pendente.";
  const total = nomes.reduce((s, n) => s + Number(linhas[n] || 0), 0);
  const detalhe = nomes
    .map((n) => `${n === "TABPR" ? "Preços da região (junto com produtos)" : nomeTabela(n)}: ${linhas[n]}`)
    .join("\n");
  const limite = Number((r && r.limiteRegistros) || 0);
  const avisoLimite = limite > 0 ? `\nAtenção: a API limitou esta carga a ${limite} registros por tabela.` : "";
  if (!total) return `Carga concluída.\n${detalhe}\nNenhum registro novo desde a última carga.${avisoLimite}`;
  return `Carga concluída.\n${detalhe}${avisoLimite}`;
}

function oferecerGrupos(texto) {
  estado.dialogo = {
    titulo: "Carga de dados",
    texto,
    botoes: `<button class="btn" id="dlg-grupos">Escolher grupos</button><button class="btn-sec" id="dlg-fechar">Fechar</button>`,
  };
  desenhar();
}

async function fazerCarga(completa, grupos) {
  estado.caixa.erro = completa ? "Carga completa em andamento…" : grupos ? "Carga seletiva em andamento…" : "Carga do dia em andamento…";
  desenhar();
  try {
    const corpo = grupos ? { completa: !!completa, grupos } : { completa: !!completa };
    const r = await api("POST", "/totem/carga", corpo);
    await carregar();
    estado.tela = "caixa";
    estado.caixa.vista = "menu";
    estado.caixa.erro = "";
    if (!completa && !grupos && !r.pendente) {
      oferecerGrupos("Não há carga pendente no WinThor. Deseja escolher o que atualizar?");
      return;
    }
    oferecerGrupos(`${resumoCarga(r)}\n\nPara atualizar só alguns cadastros, escolha os grupos.`);
  } catch (e) {
    if (await recuperarSessao(e.message)) return;
    estado.dialogo = {
      titulo: "Carga de dados",
      texto: e.message || "A carga não foi concluída.",
      botoes: `<button class="btn" id="dlg-grupos">Escolher grupos</button><button class="btn-sec" id="dlg-fechar">Fechar</button>`,
    };
    estado.caixa.erro = e.message || "A carga não foi concluída.";
    desenhar();
  }
}

async function atualizarCargaSeletiva() {
  const g = gruposDaTela();
  if (!g.completa && !g.cliente && !g.produto && !g.preco && !g.empregado && !g.planoForma && !g.fiscal) {
    estado.caixa.erro = "Marque ao menos um grupo para atualizar.";
    desenhar();
    return;
  }
  await fazerCarga(!!g.completa, g.completa ? null : g);
}

async function salvarParams() {
  try {
    await api("PUT", "/totem/parametros", {
      ociosoSegundos: Number($("#p-ocioso").value),
      avisoSegundos: Number($("#p-aviso").value),
      pixTimeoutSegundos: Number($("#p-pix").value),
      gaiola: Number($("#p-gaiola").value),
      listarCarteiraDigital: $("#p-carteira") && $("#p-carteira").checked ? "S" : "N",
    });
    estado.caixa.erro = "Parâmetros do totem gravados.";
    await carregar();
    estado.tela = "caixa";
    estado.caixa.vista = "params";
    desenhar();
  } catch (e) {
    estado.caixa.erro = e.message;
    desenhar();
  }
}

function pedirCancelamento(tipo, codigo) {
  const flag = tipo === "item" ? estado.dados.parametros.cancelarItem : estado.dados.parametros.cancelarVenda;
  if (flag === "S") return executarCancelamento(tipo, codigo, null);
  estado.supervisor = { matricula: "", senha: "", erro: "", acao: { tipo, codigo } };
  estado.dialogo = {
    titulo: tipo === "item" ? "Cancelar item" : "Cancelar venda",
    texto: "O WinThor pede a matrícula e a senha do supervisor.",
    botoes: `<label class="esq">Matrícula</label><input id="sup-mat" inputmode="numeric" /><label class="esq">Senha</label><input id="sup-senha" type="password" /><button class="btn" id="sup-ok">Liberar</button><button class="btn-sec" id="sup-nao">Voltar</button>`,
  };
  desenhar();
}

async function executarCancelamento(tipo, codigo, supervisor) {
  try {
    if (tipo === "item") {
      estado.compra = await api("DELETE", `/compra/item/${codigo}`, supervisor ? { supervisor } : {});
    } else {
      estado.compra = await api("DELETE", "/compra/atual", supervisor ? { supervisor } : {});
    }
    estado.dialogo = null;
    estado.caixa.erro = tipo === "item" ? "Item cancelado." : "";
    if (tipo === "venda") {
      estado.caixa.vista = "menu";
      estado.tela = "inicio";
      estado.ultimo = null;
      await api("POST", "/totem/caixa/sair");
    }
    await carregar();
    if (tipo === "item") {
      estado.tela = "caixa";
      estado.caixa.vista = "item";
    }
    desenhar();
  } catch (e) {
    estado.caixa.erro = e.message;
    if (estado.dialogo) {
      estado.dialogo.texto = e.message;
      desenhar();
    } else desenhar();
  }
}

async function sairOperador() {
  estado.caixa.senha = $("#cx-senha") ? $("#cx-senha").value : estado.caixa.senha;
  try {
    await api("POST", "/sessao/logout", { senha: estado.caixa.senha });
    estado.caixa = { matricula: "", senha: "", erro: "", vista: "login" };
    estado.tela = "login";
    await carregar();
  } catch (e) {
    if (await recuperarSessao(e.message)) return;
    estado.caixa.erro = e.message;
    desenhar();
  }
}

async function depoisDoPagamento(compra) {
  estado.compra = compra || estado.compra;
  estado.valorPagamento = "";
  estado.pix = null;
  estado.cartao = null;
  if (faltaDaCompra() > 0.009) {
    estado.aviso = "Pagamento registrado. Escolha a forma para o valor que falta.";
    estado.tela = "pagar";
    desenhar();
    return;
  }
  await concluirVenda();
}

async function escolherForma(forma, tipo) {
  if (estado.espera) {
    mostrarSegundoToque();
    return;
  }
  try {
    const valor = valorDigitado();
    if (!(valor > 0)) throw new Error("Informe o valor deste pagamento.");
    if (valor - faltaDaCompra() > 0.009) throw new Error("O valor não pode ser maior que o saldo da venda.");
    estado.valorPagamento = String(valor.toFixed(2)).replace(".", ",");
    estado.valorEscolhido = valor;
    if (tipo === "qr") {
      await comEspera("Gerando o Pix. Aguarde um instante…", async () => {
        estado.pix = await api("POST", "/compra/pix", { forma, valor }, 75000);
        estado.pix.forma = forma;
        estado.tela = "pix";
      });
      if (estado.tela !== "pix" || !estado.pix) {
        desenhar();
        return;
      }
      desenhar();
      acompanharPix();
    } else if (forma === "credito" && estado.parcelas <= 1) {
      estado.cartao = forma;
      estado.dialogo = {
        titulo: "Em quantas vezes?",
        texto: `Valor ${dinheiro(valor)}. Escolha as parcelas do crédito.`,
        botoes: [1, 2, 3, 6, 12]
          .map((n) => `<button class="btn" data-parc="${n}">${n}x de ${dinheiro(valor / n)}</button>`)
          .join(""),
      };
      desenhar();
    } else {
      estado.cartao = forma;
      estado.tela = "cartao";
      desenhar();
      await concluirCartao();
    }
  } catch (e) {
    estado.espera = "";
    estado.problema = { tipo: "formas", msg: e.message };
    estado.tela = "problema";
    desenhar();
  }
}

function acompanharPix() {
  pararPoll();
  falhasPix = 0;
  const limite = Date.now() + ((estado.dados && estado.dados.pixTimeoutSegundos) || 120) * 1000 * fator();
  estado.poll = setInterval(async () => {
    if (Date.now() > limite) {
      pararPoll();
      estado.problema = { tipo: "pagamento", msg: "O Pix expirou. Tente de novo ou escolha outra forma." };
      estado.tela = "problema";
      desenhar();
      return;
    }
    try {
      const st = await api("GET", "/compra/pix", undefined, 20000);
      falhasPix = 0;
      const status = $("#pix-status");
      if (status) status.innerHTML = `Aguardando a confirmação do pagamento<span class="pontos" aria-hidden="true"></span>`;
      if (st.status === "aprovado") {
        pararPoll();
        await depoisDoPagamento(st.compra);
      } else if (st.status === "cancelado" || st.status === "recusado") {
        pararPoll();
        estado.problema = { tipo: "pagamento", msg: st.mensagem || "O pagamento não foi concluído." };
        estado.tela = "problema";
        desenhar();
      }
    } catch (_) {
      falhasPix += 1;
      const status = $("#pix-status");
      if (status && falhasPix >= 3) {
        status.textContent = "Ainda conferindo o pagamento. A tela continua ativa.";
      }
    }
  }, 1500 * fator());
}

async function concluirCartao() {
  if (estado.tela !== "cartao") return;
  try {
    const compra = await comEspera("Confirmando o cartão…", () =>
      api("POST", "/compra/cartao", {
        forma: estado.cartao,
        parcelas: estado.parcelas,
        aprovado: true,
        valor: estado.valorEscolhido || faltaDaCompra(),
      })
    );
    if (!compra) return;
    await depoisDoPagamento(compra);
  } catch (e) {
    estado.espera = "";
    estado.problema = { tipo: "pagamento", msg: e.message };
    estado.tela = "problema";
    desenhar();
  }
}

async function concluirVenda() {
  try {
    await comEspera("Pagamento confirmado. Emitindo a nota…", async () => {
      estado.cupom = await api("POST", "/compra/finalizar", undefined, 90000);
    });
    if (estado.cupom) imprimir();
    else desenhar();
  } catch (e) {
    estado.espera = "";
    estado.problema = { tipo: "venda", msg: e.message };
    estado.tela = "problema";
    desenhar();
  }
}

function imprimir() {
  estado.tela = "cupom";
  desenhar();
}

function abrirGaiola() {
  estado.tela = "retirar";
  desenhar();
}

async function entrar() {
  estado.login.matricula = $("#matricula") ? $("#matricula").value : estado.login.matricula;
  estado.login.senha = $("#senha") ? $("#senha").value : estado.login.senha;
  try {
    await api("POST", "/totem/login", { matricula: Number(estado.login.matricula), senha: estado.login.senha });
    estado.login = { matricula: "", senha: "", erro: "" };
    estado.tela = "inicio";
    await carregar();
  } catch (e) {
    estado.login.erro = e.message;
    desenhar();
  }
}

async function voltarInicio() {
  pararPoll();
  const lojaComItens = estado.dados && estado.dados.modo === "loja" && estado.compra && (estado.compra.itens || []).length;
  if (!lojaComItens) {
    try {
      await api("DELETE", "/compra/atual");
    } catch (_) {}
  }
  estado.tela = lojaComItens ? "compras" : "inicio";
  if (!lojaComItens) {
    estado.compra = { itens: [], total: 0 };
    estado.ultimo = null;
    estado.cupom = null;
    estado.problema = null;
    estado.parcelas = 1;
  }
  estado.aviso = "";
  estado.dialogo = null;
  await carregar();
}

function pararPoll() {
  if (estado.poll) clearInterval(estado.poll);
  estado.poll = null;
}

function armarOcioso() {
  clearTimeout(estado.ocioso);
  const ocioso = ((estado.dados && estado.dados.ociosoSegundos) || 60) * 1000 * fator();
  const aviso = ((estado.dados && estado.dados.avisoSegundos) || 15) * 1000 * fator();
  estado.ocioso = setTimeout(() => {
    if (estado.tela !== "compras" && estado.tela !== "pagar") return;
    let resta = Math.round(aviso / 1000);
    const loja = estado.dados && estado.dados.modo === "loja";
    estado.dialogo = {
      titulo: "Você ainda está aí?",
      texto: loja
        ? `Se ninguém tocar na tela, o atendente será chamado em ${resta} segundos.`
        : `Sua compra será cancelada em ${resta} segundos.`,
      botoes: `<button class="btn" id="continuar">Continuar comprando</button>`,
    };
    desenhar();
    const t = setInterval(() => {
      resta -= 1;
      if (resta <= 0) {
        clearInterval(t);
        if (estado.dados && estado.dados.modo === "loja" && (estado.compra.itens || []).length) {
          estado.dialogo = {
            titulo: "Chame o atendente",
            texto: "A compra ficou parada. O atendente entra no caixa para continuar ou cancelar.",
            botoes: `<button class="btn" id="continuar">Continuar comprando</button><button class="btn-sec" id="chamar-ocioso">Chamar atendente</button>`,
          };
          desenhar();
        } else voltarInicio();
      } else if (estado.dialogo) {
        const lojaAgora = estado.dados && estado.dados.modo === "loja";
        estado.dialogo.texto = lojaAgora
          ? `Se ninguém tocar na tela, o atendente será chamado em ${resta} segundos.`
          : `Sua compra será cancelada em ${resta} segundos.`;
        const p = $(".dialogo p");
        if (p) p.textContent = estado.dialogo.texto;
      }
    }, 1000 * fator());
  }, ocioso);
}

function layoutHorizontal() {
  const pedido = new URLSearchParams(location.search).get("layout");
  if (pedido === "horizontal") return true;
  if (pedido === "vertical") return false;
  return window.innerWidth > window.innerHeight;
}

function ajustar() {
  document.body.classList.toggle("horizontal", layoutHorizontal());
  const root = $("#root");
  if (!root) return;
  root.style.transform = "none";
  root.style.width = "100%";
  root.style.height = "100%";
}

let buffer = "";
let ultimo = 0;
window.addEventListener("keydown", (e) => {
  if (estado.espera || estado.tela === "login" || estado.tela === "caixa" || estado.dialogo) return;
  if (estado.tela === "configurar") {
    if (e.target && (e.target.id === "cfg-serial" || e.target.id === "cfg-conexao")) return;
    const agoraCfg = Date.now();
    if (agoraCfg - ultimo > 100) buffer = "";
    ultimo = agoraCfg;
    if (e.key === "Enter") {
      if (buffer.length >= 20) {
        estado.config.conexao = buffer;
        registrarQr();
      }
      buffer = "";
      return;
    }
    if (e.key.length === 1) buffer += e.key;
    return;
  }
  const agora = Date.now();
  if (agora - ultimo > 100) buffer = "";
  ultimo = agora;
  if (e.key === "Enter") {
    if (buffer.length >= 8) ler(buffer);
    buffer = "";
    return;
  }
  if (/^[0-9A-Za-z-]$/.test(e.key)) buffer += e.key;
});
["pointerdown", "click"].forEach((ev) => window.addEventListener(ev, noToqueTela, true));
["pointerdown", "keydown", "wheel"].forEach((ev) => window.addEventListener(ev, () => {
  if (estado.tela === "compras" || estado.tela === "pagar") armarOcioso();
}));
window.addEventListener("resize", ajustar);
ajustar();
carregar().catch((e) => {
  $("#root").innerHTML = `<main class="inicio"><h1>Totem indisponível</h1><p>${e.message}</p></main>`;
});
vigiarCaixa().catch(() => {});
