import { Controller } from "@hotwired/stimulus"

// Convênio sem limite: desativa o campo de tempo abonado, que não se aplica.
export default class extends Controller {
  static targets = ["checkbox", "minutes"]

  connect() {
    this.toggle()
  }

  toggle() {
    this.minutesTarget.disabled = this.checkboxTarget.checked
  }
}
