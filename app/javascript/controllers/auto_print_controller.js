import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Imprime o ticket assim que a página abre e, ao fechar o diálogo de
// impressão, volta para a tela de entrada.
//
// O elemento se remove antes de imprimir, então uma cópia da página
// guardada pelo Turbo (botão "voltar") não imprime de novo.
export default class extends Controller {
  static values = { returnUrl: String }

  connect() {
    const returnUrl = this.returnUrlValue
    this.element.remove()

    if (returnUrl) {
      window.addEventListener("afterprint", () => Turbo.visit(returnUrl), { once: true })
    }

    // Espera a página terminar de desenhar antes de abrir a impressão
    requestAnimationFrame(() => setTimeout(() => window.print(), 50))
  }
}
