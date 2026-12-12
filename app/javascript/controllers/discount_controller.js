import { Controller } from "@hotwired/stimulus"

// Na saída: mostra o desconto e exige o motivo quando o valor recebido
// é menor que o devido.
export default class extends Controller {
  static targets = ["paid", "reasonField", "reason", "summary"]
  static values = { due: Number }

  connect() {
    this.update()
  }

  update() {
    const paid = this.parse(this.paidTarget.value)
    const discount = paid === null ? 0 : Math.round((this.dueValue - paid) * 100) / 100
    const discounted = discount > 0

    this.reasonFieldTarget.hidden = !discounted
    this.reasonTarget.required = discounted
    this.summaryTarget.hidden = !discounted
    if (discounted) {
      this.summaryTarget.textContent = `Desconto de ${this.format(discount)}`
    }
  }

  parse(value) {
    let text = value.replace(/R\$|\s/g, "")
    if (text === "") return null
    if (text.includes(",")) text = text.replace(/\./g, "").replace(",", ".")
    const number = Number(text)
    return Number.isFinite(number) ? number : null
  }

  format(value) {
    return value.toLocaleString("pt-BR", { style: "currency", currency: "BRL" })
  }
}
