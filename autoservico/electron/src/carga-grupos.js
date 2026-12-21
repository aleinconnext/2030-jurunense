/**
 * Grupos da carga seletiva, iguais ao POS Android e ao uPDV.UI.EscolherCarga.
 * Cliente entra incremental; produto e preço recarregam o cadastro marcado.
 */

const FLAGS_PERMITIDOS = [
  "ATUALIZACLIENTE",
  "ATUALIZAPRODUTO",
  "ATUALIZAPRECOREGIAO",
  "ATUALIZAPRECOEMBALAGEM",
  "ATUALIZACESTABASICA",
  "ATUALIZAEMPREGADO",
  "ATUALIZAPLANO",
  "ATUALIZAFORMAPG",
  "ATUALIZAPCCOMISSAOPLPAG",
  "ATUALIZAPCCOMISSAOUSUR",
  "ATUALIZALAYOUT",
  "ATUALIZASETOR",
  "ATUALIZATRIBUTACAO",
  "ATUALIZACFO",
];

const GRUPOS_PADRAO = {
  cliente: true,
  produto: false,
  preco: false,
  empregado: false,
  planoForma: false,
  fiscal: false,
  completa: false,
};

function flagsDosGrupos(grupos) {
  const g = grupos || {};
  if (g.completa) return { completa: true, flags: [] };
  const flags = [];
  if (g.cliente) flags.push("ATUALIZACLIENTE");
  if (g.produto) flags.push("ATUALIZAPRODUTO");
  if (g.preco) flags.push("ATUALIZAPRECOREGIAO", "ATUALIZAPRECOEMBALAGEM", "ATUALIZACESTABASICA");
  if (g.empregado) flags.push("ATUALIZAEMPREGADO");
  if (g.planoForma) {
    flags.push("ATUALIZAPLANO", "ATUALIZAFORMAPG", "ATUALIZAPCCOMISSAOPLPAG", "ATUALIZAPCCOMISSAOUSUR");
  }
  if (g.fiscal) flags.push("ATUALIZALAYOUT", "ATUALIZASETOR", "ATUALIZATRIBUTACAO", "ATUALIZACFO");
  return { completa: false, flags };
}

function normalizarFlags(flags) {
  const saida = [];
  for (const bruto of flags || []) {
    const nome = String(bruto || "")
      .trim()
      .toUpperCase();
    if (!nome) continue;
    if (!FLAGS_PERMITIDOS.includes(nome)) {
      const err = new Error("Grupo de carga inválido.");
      err.status = 422;
      throw err;
    }
    if (!saida.includes(nome)) saida.push(nome);
  }
  return saida;
}

function pedidoCarga(corpo) {
  const c = corpo || {};
  if (c.completa === true) return { completa: true, flags: [], seletiva: true };
  if (c.grupos && typeof c.grupos === "object") {
    const pedido = flagsDosGrupos({ ...c.grupos, completa: false });
    return { completa: false, flags: pedido.flags, seletiva: true };
  }
  if (Array.isArray(c.flags) && c.flags.length) {
    return { completa: false, flags: normalizarFlags(c.flags), seletiva: true };
  }
  return { completa: c.completa === true, flags: [], seletiva: false };
}

module.exports = { FLAGS_PERMITIDOS, GRUPOS_PADRAO, flagsDosGrupos, normalizarFlags, pedidoCarga };
