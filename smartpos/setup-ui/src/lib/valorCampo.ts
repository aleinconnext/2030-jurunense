export function paraDatetimeLocal(valor: string) {
  const texto = valor.trim()
  if (!texto) return ""
  const br = /^(\d{2})\/(\d{2})\/(\d{4})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$/.exec(texto)
  if (br) {
    return br[3] + "-" + br[2] + "-" + br[1] + "T" + (br[4] || "00") + ":" + (br[5] || "00") + ":" + (br[6] || "00")
  }
  const iso = /^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$/.exec(texto)
  if (iso) {
    return iso[1] + "-" + iso[2] + "-" + iso[3] + "T" + (iso[4] || "00") + ":" + (iso[5] || "00") + ":" + (iso[6] || "00")
  }
  return ""
}

export function deDatetimeLocal(valor: string) {
  if (!valor) return ""
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::(\d{2}))?/.exec(valor)
  if (!m) return valor
  return m[3] + "/" + m[2] + "/" + m[1] + " " + m[4] + ":" + m[5] + ":" + (m[6] || "00")
}

export function filtrarNumero(valor: string) {
  const limpo = valor.replace(",", ".")
  if (limpo === "" || limpo === "-" || limpo === "." || limpo === "-.") return limpo
  return /^-?\d*(\.\d*)?$/.test(limpo) ? limpo : null
}
