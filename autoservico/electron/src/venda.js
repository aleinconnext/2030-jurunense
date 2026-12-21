function arred(valor, casas) {
  const fator = 10 ** casas;
  if (valor >= 0) return Math.floor(valor * fator + 0.5) / fator;
  return Math.ceil(valor * fator - 0.5) / fator;
}

function cpfValido(cpf) {
  const d = String(cpf).replace(/\D/g, "").split("").map(Number);
  if (d.length !== 11 || d.every((x) => x === d[0])) return false;
  const dv = (ate) => {
    const soma = d.slice(0, ate).reduce((s, n, i) => s + n * (ate + 1 - i), 0);
    const r = (soma * 10) % 11;
    return r === 10 ? 0 : r;
  };
  return dv(9) === d[9] && dv(10) === d[10];
}

function compraVazia() {
  return { aberta: false, itens: [], pagamentos: [], cpf: null, horaInicio: null };
}

function total(compra) {
  return arred(compra.itens.reduce((s, i) => s + i.total, 0), 2);
}
function pago(compra) {
  return arred(compra.pagamentos.reduce((s, p) => s + p.valor, 0), 2);
}
function falta(compra) {
  return arred(Math.max(0, total(compra) - pago(compra)), 2);
}

function valorPagamento(valor, saldo) {
  if (valor == null || valor === "") return saldo;
  let texto = String(valor).trim();
  if (texto.includes(",")) texto = texto.replace(/\./g, "").replace(",", ".");
  const n = arred(Number(texto), 2);
  if (!(n > 0)) return 0;
  return n;
}

module.exports = { arred, cpfValido, compraVazia, total, pago, falta, valorPagamento };
