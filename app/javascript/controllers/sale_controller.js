import { Controller } from "@hotwired/stimulus"

// Na venda de produtos: soma o total pelas quantidades, mostra os botões
// − e + de cada produto e, em dinheiro, o troco a partir do valor entregue.
export default class extends Controller {
  static targets = ["quantity", "stepper", "total", "tenderedField", "tendered", "change"]

  connect() {
    this.stepperTargets.forEach((button) => { button.hidden = false })
    this.update()
  }

  increment({ params: { field } }) {
    this.step(field, 1)
  }

  decrement({ params: { field } }) {
    this.step(field, -1)
  }

  step(id, delta) {
    const input = this.element.querySelector(`#${id}`)
    const value = Math.max((parseInt(input.value, 10) || 0) + delta, 0)
    input.value = value === 0 ? "" : value
    this.update()
  }

  update() {
    const total = this.total()
    this.totalTarget.textContent = this.formatMoney(total)

    const cash = this.element.querySelector("input[name=payment_method][value=cash]")?.checked
    this.tenderedFieldTarget.hidden = !cash
    if (!cash) this.tenderedTarget.value = ""
    this.updateChange(total)
  }

  updateChange(total) {
    const tendered = this.parse(this.tenderedTarget.value)
    const target = this.changeTarget
    target.hidden = tendered === null || total === 0
    if (target.hidden) return

    const change = Math.round((tendered - total) * 100) / 100
    target.classList.toggle("error", change < 0)
    target.textContent = change < 0
      ? `Entregue ${this.formatMoney(tendered)} é menos que o total.`
      : `Troco: ${this.formatMoney(change)}`
  }

  total() {
    const cents = this.quantityTargets.reduce((sum, input) => {
      const quantity = parseInt(input.value, 10)
      return quantity > 0 ? sum + quantity * Math.round(Number(input.dataset.price) * 100) : sum
    }, 0)
    return cents / 100
  }

  parse(value) {
    let text = value.replace(/R\$|\s/g, "")
    if (text === "") return null
    if (text.includes(",")) text = text.replace(/\./g, "").replace(",", ".")
    const number = Number(text)
    return Number.isFinite(number) ? number : null
  }

  formatMoney(value) {
    return value.toLocaleString("pt-BR", { style: "currency", currency: "BRL" })
  }
}
