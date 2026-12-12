import { Controller } from "@hotwired/stimulus"

// Imprime a página atual (ex.: ticket de entrada)
export default class extends Controller {
  print(event) {
    event.preventDefault()
    window.print()
  }
}
