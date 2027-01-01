import { Controller } from "@hotwired/stimulus"

// Depósito: soma o dinheiro marcado (turnos e valores iniciais) e compara com o valor depositado.
export default class extends Controller {
  static targets = ["item", "all", "total", "amount", "status"]

  connect() {
    this.update()
  }

  toggleAll() {
    this.itemTargets.forEach((item) => { item.checked = this.allTarget.checked })
    this.update()
  }

  update() {
    const checked = this.itemTargets.filter((item) => item.checked)
    const total = checked.reduce((sum, item) => sum + Number(item.dataset.cents), 0)

    this.allTarget.checked = checked.length === this.itemTargets.length
    this.allTarget.indeterminate = checked.length > 0 && !this.allTarget.checked
    this.totalTarget.textContent = this.format(total)
    this.showDifference(checked.length, total)
  }

  showDifference(count, total) {
    const amount = this.parse(this.amountTarget.value)
    const difference = amount - total
    let text = ""

    if (count > 0 && amount !== null && difference !== 0) {
      text = `${this.format(Math.abs(difference))} ${difference > 0 ? "a mais" : "a menos"} que o dinheiro marcado.`
    }
    this.statusTarget.textContent = text
  }

  // Mesmas regras de MoneyParams#parse_money, em centavos; null se não der para ler
  parse(value) {
    let text = value.replace(/R\$|\s/g, "")
    if (text.includes(",")) text = text.replaceAll(".", "").replace(",", ".")
    return /^\d+(\.\d{1,2})?$/.test(text) ? Math.round(Number(text) * 100) : null
  }

  format(cents) {
    return (cents / 100).toLocaleString("pt-BR", { minimumFractionDigits: 2, maximumFractionDigits: 2 })
  }
}
