class ErroTotem extends Error {
  constructor(status, mensagem) {
    super(mensagem);
    this.status = status;
    this.mensagem = mensagem;
  }
}

function regra(mensagem) {
  return new ErroTotem(422, mensagem);
}
function conflito(mensagem) {
  return new ErroTotem(409, mensagem);
}
function naoEncontrado(mensagem) {
  return new ErroTotem(404, mensagem);
}

module.exports = { ErroTotem, regra, conflito, naoEncontrado };
