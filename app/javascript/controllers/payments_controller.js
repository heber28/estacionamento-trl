import { Controller } from "@hotwired/stimulus"

// Na saída: soma os valores de cada forma de pagamento, mostra quanto falta
// ou sobra e exige o motivo quando o total recebido é menor que o devido.
// Ao entrar num campo vazio, preenche com o que ainda falta receber.
// Em dinheiro, o valor entregue pelo cliente preenche o campo Dinheiro (até o
// que falta) e mostra o troco.
export default class extends Controller {
  static targets = ["amount", "cash", "tendered", "change", "status", "reasonField", "reason"]
  static values = { due: Number, submitted: Boolean }

  connect() {
    this.touched = this.submittedValue || this.amountTargets.some((input) => input.value.trim() !== "")
    // Dinheiro preenchido a partir do valor entregue (e não digitado pelo operador)
    this.cashFromTendered = false
    this.update()
  }

  tender() {
    this.touched = true
    const tendered = this.parse(this.tenderedTarget.value)
    if (tendered !== null && (this.cashFromTendered || this.cashTarget.value.trim() === "")) {
      this.cashFromTendered = true
      this.setCashFromTendered(tendered)
    }
    this.update()
  }

  fill(event) {
    const input = event.target
    const remaining = this.remaining()
    if (input.value.trim() === "" && remaining > 0) {
      input.value = this.formatNumber(remaining)
      input.select()
    }
    this.touched = true
    this.update()
  }

  update(event) {
    if (event) this.touched = true
    if (this.hasCashTarget && event?.type === "input") {
      if (event.target === this.cashTarget) {
        this.cashFromTendered = false
      } else if (this.cashFromTendered) {
        // Mudou outra forma: o dinheiro se ajusta ao que sobrou
        const tendered = this.parse(this.tenderedTarget.value)
        if (tendered !== null) this.setCashFromTendered(tendered)
      }
    }
    this.updateChange()

    const remaining = this.remaining()
    const total = Math.round((this.dueValue - remaining) * 100) / 100
    const missing = remaining > 0
    const showReason = missing && this.touched

    this.reasonFieldTarget.hidden = !showReason
    this.reasonTarget.required = showReason

    const status = this.statusTarget
    status.classList.remove("ok", "warning", "error")
    if (this.dueValue === 0) {
      status.textContent = "Nada a cobrar."
      status.classList.add("ok")
    } else if (remaining < 0) {
      status.textContent = `Recebido ${this.formatMoney(total)}: passa ${this.formatMoney(-remaining)} do valor devido.`
      status.classList.add("error")
    } else if (missing && total > 0) {
      status.textContent = `Recebido ${this.formatMoney(total)}. Falta ${this.formatMoney(remaining)}: será registrado como desconto.`
      status.classList.add("warning")
    } else if (missing) {
      status.textContent = `Falta receber ${this.formatMoney(remaining)}.`
    } else {
      status.textContent = `Total recebido: ${this.formatMoney(total)}.`
      status.classList.add("ok")
    }
  }

  setCashFromTendered(tendered) {
    const others = this.amountTargets
      .filter((input) => input !== this.cashTarget)
      .reduce((sum, input) => sum + (this.parse(input.value) || 0), 0)
    const owed = Math.max(Math.round((this.dueValue - others) * 100) / 100, 0)
    const cash = Math.min(tendered, owed)
    this.cashTarget.value = cash > 0 ? this.formatNumber(cash) : ""
  }

  updateChange() {
    if (!this.hasChangeTarget) return

    const tendered = this.parse(this.tenderedTarget.value)
    const cash = this.parse(this.cashTarget.value) || 0
    const change = tendered === null ? null : Math.round((tendered - cash) * 100) / 100
    const target = this.changeTarget

    target.hidden = change === null || (cash === 0 && tendered === 0)
    target.classList.toggle("error", change !== null && change < 0)
    if (change === null) return

    target.textContent = change < 0
      ? `Entregue ${this.formatMoney(tendered)} é menos que os ${this.formatMoney(cash)} em dinheiro.`
      : `Troco: ${this.formatMoney(change)}`
  }

  remaining() {
    const total = this.amountTargets.reduce((sum, input) => sum + (this.parse(input.value) || 0), 0)
    return Math.round((this.dueValue - total) * 100) / 100
  }

  parse(value) {
    let text = value.replace(/R\$|\s/g, "")
    if (text === "") return null
    if (text.includes(",")) text = text.replace(/\./g, "").replace(",", ".")
    const number = Number(text)
    return Number.isFinite(number) ? number : null
  }

  formatNumber(value) {
    return value.toLocaleString("pt-BR", { minimumFractionDigits: 2, maximumFractionDigits: 2 })
  }

  formatMoney(value) {
    return value.toLocaleString("pt-BR", { style: "currency", currency: "BRL" })
  }
}
