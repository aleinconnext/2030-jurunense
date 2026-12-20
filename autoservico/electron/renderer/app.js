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
  letraMaior: false,
  dialogo: null,
  ocioso: null,
  poll: null,
  parcelas: 1,
  login: { matricula: "", senha: "", erro: "" },
};

async function api(metodo, caminho, corpo) {
  const r = await fetch(caminho, {
    method: metodo,
    headers: { "Content-Type": "application/json", Accept: "application/json" },
    body: corpo ? JSON.stringify(corpo) : undefined,
  });
  const t = await r.text();
  const j = t ? JSON.parse(t) : {};
  if (!r.ok) throw new Error(j.erro || "Erro no totem.");
  return j;
}

function dinheiro(v) {
  return (v || 0).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

function fator() {
  return 1;
}

function precisaLogin() {
  return estado.dados && estado.dados.modo === "loja" && estado.dados.cargaOk && !estado.dados.logado;
}

async function carregar() {
  const antes = estado.dados;
  estado.dados = await api("GET", "/totem/estado");
  estado.compra = estado.dados.compra;
  if (precisaLogin() && estado.tela !== "login") estado.tela = "login";
  if (estado.dados.modo === "loja" && !estado.dados.cargaOk) estado.tela = "login";
  if (estado.dados.logado && estado.tela === "login") estado.tela = "inicio";
  const digitando = estado.tela === "login" && antes && antes.cargaOk && estado.dados.cargaOk && !estado.dados.logado;
  if (!digitando) desenhar();
  if (estado.dados.modo === "loja" && (!estado.dados.cargaOk || !estado.dados.logado)) {
    setTimeout(() => carregar().catch(() => {}), 2000);
  }
}

function cabecalho() {
  const d = estado.dados || { loja: { nome: "Jurunense Homecenter", filial: "Matriz" } };
  return `<header>
    <div class="marca">
      <img src="/assets/logo.png?v=2" alt="Jurunense" />
      <span>${d.loja.nome} · ${d.loja.filial}</span>
    </div>
    <div class="acoes">
      <button class="btn letra" id="letra">${estado.letraMaior ? "Letra normal" : "Letra maior"}</button>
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
      <h1>${itens.length ? "Passe o próximo produto" : "Passe o primeiro produto no leitor"}</h1>
      <p>Aponte o código de barras para a luz vermelha do leitor. Quando terminar, toque em <b>Finalizar compra</b>.</p>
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
                .map(
                  (i) => `<li>
                    <div class="item-topo"><span>${i.descricao}</span><button data-rem="${i.codigo}" aria-label="Remover ${i.descricao}">✕</button></div>
                    <div class="qtd"><div>
                      <button data-menos="${i.codigo}" aria-label="Menos um ${i.descricao}">−</button>
                      <span>${i.qtd}</span>
                      <button data-mais="${i.codigo}" aria-label="Mais um ${i.descricao}">+</button>
                    </div><b>${dinheiro(i.total)}</b></div>
                  </li>`
                )
                .join("")
        }
      </ul>
      <div class="total"><span>Total</span><b>${dinheiro(total)}</b></div>
      <div class="acoes-carrinho">
        <button class="btn btn-azul" id="finalizar" ${itens.length ? "" : "disabled"}>Finalizar compra</button>
        <button class="btn-sec" id="cancelar" style="color:#131d52;border-color:#c9cde0">Cancelar compra</button>
      </div>
    </aside>
  </main>`;
}

function telaPagar() {
  const formas = (estado.dados && estado.dados.formas) || [];
  const cpf = estado.compra.cpf || "";
  return `${etapas("pagar")}<main class="pagar">
    <button class="btn-sec" id="voltar-scan" style="align-self:flex-start">Voltar</button>
    <h1>Como você quer pagar?</h1>
    <p>Total: ${dinheiro(estado.compra.total)}</p>
    <div class="cpf-nota">
      <label for="cpf">CPF na nota (opcional)</label>
      <div class="linha-cpf">
        <input id="cpf" inputmode="numeric" maxlength="14" placeholder="000.000.000-00" value="${cpf}" />
        <button class="btn-sec" id="gravar-cpf">Informar</button>
        <button class="btn-sec" id="sem-cpf">Não informar</button>
      </div>
      ${estado.aviso ? `<p class="aviso">${estado.aviso}</p>` : ""}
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
    <p>Abra o aplicativo do seu banco, escaneie o QR Code e confirme o valor de ${dinheiro(p.valor || estado.compra.total)}.</p>
    ${p.qrcodePngBase64 ? `<img alt="QR Code Pix" src="data:image/png;base64,${p.qrcodePngBase64}" />` : ""}
    <p>Aguardando a confirmação do pagamento…</p>
    <button class="btn-sec" id="outra-forma">Cancelar e escolher outra forma</button>
  </main>`;
}

function telaCartao() {
  return `${etapas("pagar")}<main class="pix">
    <h1>${estado.cartao === "debito" ? "Cartão de débito" : "Crédito parcelado"}</h1>
    <p>Siga as instruções da maquininha</p>
    <p>Aguardando a aprovação…</p>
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

function dialogoHtml() {
  if (!estado.dialogo) return "";
  const d = estado.dialogo;
  return `<div class="dialogo" role="dialog" aria-modal="true" aria-label="${d.titulo}">
    <div class="caixa"><h2>${d.titulo}</h2><p>${d.texto}</p><div class="coluna">${d.botoes}</div></div>
  </div>`;
}

function desenhar() {
  const root = $("#root");
  root.classList.toggle("grande", estado.letraMaior);
  let corpo = "";
  if (estado.tela === "login") corpo = telaLogin();
  else if (estado.tela === "inicio") corpo = telaInicio();
  else if (estado.tela === "compras") corpo = telaScan();
  else if (estado.tela === "pagar") corpo = telaPagar();
  else if (estado.tela === "pix") corpo = telaPix();
  else if (estado.tela === "cartao") corpo = telaCartao();
  else if (estado.tela === "cupom") corpo = telaCupom();
  else if (estado.tela === "retirar") corpo = telaRetirar();
  else if (estado.tela === "obrigado") corpo = telaObrigado();
  else if (estado.tela === "problema") corpo = telaProblema();
  root.innerHTML = `<div class="tela"><div class="faixa-azul"></div><div class="faixa-vermelha"></div>${cabecalho()}${corpo}${dialogoHtml()}</div>`;
  ligar();
  ajustar();
}

function ligar() {
  $("#letra")?.addEventListener("click", () => {
    estado.letraMaior = !estado.letraMaior;
    desenhar();
  });
  $("#atendente")?.addEventListener("click", chamar);
  $("#atendente2")?.addEventListener("click", chamar);
  $("#comecar")?.addEventListener("click", async () => {
    estado.compra = await api("POST", "/compra/iniciar");
    estado.tela = "compras";
    estado.aviso = "";
    desenhar();
    armarOcioso();
  });
  $("#finalizar")?.addEventListener("click", () => {
    estado.tela = "pagar";
    desenhar();
  });
  $("#cancelar")?.addEventListener("click", () => {
    if (!(estado.compra.itens || []).length) return voltarInicio();
    estado.dialogo = {
      titulo: "Cancelar compra",
      texto: "Os itens voltam para a prateleira e a tela inicial aparece de novo.",
      botoes: `<button class="btn" id="nao-cancela">Não, continuar comprando</button><button class="btn-sec" id="sim-cancela" style="color:#131d52;border-color:#c9cde0">Sim, cancelar</button>`,
    };
    desenhar();
  });
  $("#nao-cancela")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
  $("#sim-cancela")?.addEventListener("click", voltarInicio);
  $("#voltar-scan")?.addEventListener("click", () => {
    estado.tela = "compras";
    desenhar();
  });
  $("#gravar-cpf")?.addEventListener("click", async () => {
    try {
      estado.compra = await api("PUT", "/compra/cpf", { cpf: $("#cpf").value });
      estado.aviso = estado.compra.cpf ? "CPF informado na nota." : "";
    } catch (e) {
      estado.aviso = e.message;
    }
    desenhar();
  });
  $("#sem-cpf")?.addEventListener("click", async () => {
    estado.compra = await api("PUT", "/compra/cpf", { cpf: "" });
    estado.aviso = "";
    desenhar();
  });
  document.querySelectorAll("[data-forma]").forEach((b) => b.addEventListener("click", () => escolherForma(b.dataset.forma, b.dataset.tipo)));
  document.querySelectorAll("[data-mais]").forEach((b) => b.addEventListener("click", () => mudar(b.dataset.mais, 1)));
  document.querySelectorAll("[data-menos]").forEach((b) => b.addEventListener("click", () => mudar(b.dataset.menos, -1)));
  document.querySelectorAll("[data-rem]").forEach((b) => b.addEventListener("click", () => remover(b.dataset.rem)));
  $("#outra-forma")?.addEventListener("click", () => {
    pararPoll();
    estado.tela = "pagar";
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
}

async function chamar() {
  await api("POST", "/totem/atendente");
  estado.dialogo = { titulo: "Atendente a caminho", texto: "Ok, vou esperar.", botoes: `<button class="btn" id="ok-espera">Ok, vou esperar</button>` };
  desenhar();
  $("#ok-espera")?.addEventListener("click", () => {
    estado.dialogo = null;
    desenhar();
  });
}

async function ler(codigo) {
  if (estado.tela !== "compras") return;
  try {
    const r = await api("POST", "/compra/item", { codigo: String(codigo).trim(), qtd: 1 });
    estado.compra = r.compra;
    estado.ultimo = r.ultimo;
    estado.aviso = "";
  } catch (e) {
    estado.aviso = e.message;
  }
  desenhar();
}

async function mudar(codigo, delta) {
  try {
    estado.compra = await api("PUT", `/compra/item/${codigo}`, { delta });
    estado.aviso = "";
  } catch (e) {
    estado.aviso = e.message;
  }
  desenhar();
}

async function remover(codigo) {
  estado.compra = await api("DELETE", `/compra/item/${codigo}`);
  desenhar();
}

async function escolherForma(forma, tipo) {
  try {
    if (tipo === "qr") {
      estado.pix = await api("POST", "/compra/pix", { forma });
      estado.pix.forma = forma;
      estado.tela = "pix";
      desenhar();
      acompanharPix();
    } else if (forma === "credito" && estado.parcelas <= 1) {
      estado.cartao = forma;
      estado.dialogo = {
        titulo: "Em quantas vezes?",
        texto: `Total ${dinheiro(estado.compra.total)}. Escolha as parcelas do crédito.`,
        botoes: [1, 2, 3, 6, 12]
          .map((n) => `<button class="btn" data-parc="${n}">${n}x de ${dinheiro((estado.compra.total || 0) / n)}</button>`)
          .join(""),
      };
      desenhar();
      document.querySelectorAll("[data-parc]").forEach((b) =>
        b.addEventListener("click", () => {
          estado.parcelas = Number(b.dataset.parc);
          estado.dialogo = null;
          escolherForma("credito", "cartao");
        })
      );
    } else {
      estado.cartao = forma;
      estado.tela = "cartao";
      desenhar();
      await concluirCartao();
    }
  } catch (e) {
    estado.problema = { tipo: "formas", msg: e.message };
    estado.tela = "problema";
    desenhar();
  }
}

function acompanharPix() {
  pararPoll();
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
      const st = await api("GET", "/compra/pix");
      if (st.status === "aprovado") {
        pararPoll();
        await concluirVenda();
      } else if (st.status === "cancelado" || st.status === "recusado") {
        pararPoll();
        estado.problema = { tipo: "pagamento", msg: st.mensagem || "O pagamento não foi concluído." };
        estado.tela = "problema";
        desenhar();
      }
    } catch (_) {}
  }, 1500 * fator());
}

async function concluirCartao() {
  if (estado.tela !== "cartao") return;
  try {
    await api("POST", "/compra/cartao", { forma: estado.cartao, parcelas: estado.parcelas, aprovado: true });
    await concluirVenda();
  } catch (e) {
    estado.problema = { tipo: "pagamento", msg: e.message };
    estado.tela = "problema";
    desenhar();
  }
}

async function concluirVenda() {
  try {
    estado.cupom = await api("POST", "/compra/finalizar");
    imprimir();
  } catch (e) {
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
  try {
    await api("DELETE", "/compra/atual");
  } catch (_) {}
  estado.tela = "inicio";
  estado.compra = { itens: [], total: 0 };
  estado.ultimo = null;
  estado.aviso = "";
  estado.dialogo = null;
  estado.cupom = null;
  estado.problema = null;
  estado.parcelas = 1;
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
    estado.dialogo = {
      titulo: "Você ainda está aí?",
      texto: `Sua compra será cancelada em ${resta} segundos.`,
      botoes: `<button class="btn" id="continuar">Continuar comprando</button>`,
    };
    desenhar();
    $("#continuar")?.addEventListener("click", () => {
      estado.dialogo = null;
      desenhar();
      armarOcioso();
    });
    const t = setInterval(() => {
      resta -= 1;
      if (resta <= 0) {
        clearInterval(t);
        voltarInicio();
      }
    }, 1000 * fator());
  }, ocioso);
}

function ajustar() {
  const root = $("#root");
  const w = document.body.classList.contains("horizontal") ? 1920 : 1080;
  const h = document.body.classList.contains("horizontal") ? 1080 : 1920;
  const s = Math.min(innerWidth / w, innerHeight / h);
  root.style.transform = `translate(-50%, -50%) scale(${s})`;
}

let buffer = "";
let ultimo = 0;
window.addEventListener("keydown", (e) => {
  if (estado.tela === "login") return;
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
["pointerdown", "keydown", "wheel"].forEach((ev) => window.addEventListener(ev, () => {
  if (estado.tela === "compras" || estado.tela === "pagar") armarOcioso();
}));
window.addEventListener("resize", ajustar);
if (new URLSearchParams(location.search).get("layout") === "horizontal") document.body.classList.add("horizontal");
carregar().catch((e) => {
  $("#root").innerHTML = `<main class="inicio"><h1>Totem indisponível</h1><p>${e.message}</p></main>`;
});
