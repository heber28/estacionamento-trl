import { Controller } from "@hotwired/stimulus"

// Select com busca: a pessoa digita e a lista mostra só as opções que
// combinam, sem diferenciar maiúsculas e acentos. O select original fica
// escondido e continua sendo o campo enviado; sem JavaScript, ele aparece.
export default class extends Controller {
  static targets = ["select"]

  connect() {
    const select = this.selectTarget
    this.label = document.querySelector(`label[for="${select.id}"]`)
    this.active = -1

    this.input = document.createElement("input")
    this.list = document.createElement("ul")
    this.list.id = `${select.id}_opcoes`
    this.list.className = "searchable-options"
    this.list.setAttribute("role", "listbox")
    this.list.hidden = true

    Object.assign(this.input, { type: "text", id: `${select.id}_busca`, autocomplete: "off",
      placeholder: this.blankOption?.text || "" })
    this.input.setAttribute("role", "combobox")
    this.input.setAttribute("aria-autocomplete", "list")
    this.input.setAttribute("aria-controls", this.list.id)
    this.input.setAttribute("aria-expanded", "false")

    this.input.addEventListener("input", () => this.open(this.input.value))
    this.input.addEventListener("focus", () => this.input.select())
    this.input.addEventListener("click", () => { if (this.list.hidden) this.open("") })
    this.input.addEventListener("keydown", (event) => this.navigate(event))
    this.input.addEventListener("blur", () => this.leave())
    // mousedown vem antes do blur: não deixa o campo perder o foco
    this.list.addEventListener("mousedown", (event) => {
      event.preventDefault()
      const item = event.target.closest("[role=option]")
      if (item) this.choose(item.option)
    })

    select.hidden = true
    select.after(this.input, this.list)
    if (this.label) this.label.htmlFor = this.input.id
    this.showSelected()
  }

  // Desfaz tudo, para a página guardada pelo Turbo não duplicar o campo
  disconnect() {
    this.input.remove()
    this.list.remove()
    this.selectTarget.hidden = false
    if (this.label) this.label.htmlFor = this.selectTarget.id
  }

  get blankOption() {
    return [...this.selectTarget.options].find((option) => option.value === "")
  }

  open(query) {
    const words = this.normalize(query).split(/\s+/).filter(Boolean)
    const options = [...this.selectTarget.options].filter((option) => {
      if (option.value === "") return words.length === 0
      const text = this.normalize(option.text)
      return words.every((word) => text.includes(word))
    })

    this.list.replaceChildren(...options.map((option, index) => {
      const item = document.createElement("li")
      item.id = `${this.list.id}_${index}`
      item.option = option
      item.textContent = option.text
      item.setAttribute("role", "option")
      return item
    }))
    if (options.length === 0) {
      const empty = document.createElement("li")
      empty.className = "muted"
      empty.textContent = "Nenhum resultado"
      this.list.append(empty)
    }

    this.list.hidden = false
    this.input.setAttribute("aria-expanded", "true")
    this.activate(words.length > 0 && options.length > 0 ? 0 : -1)
  }

  close() {
    this.list.hidden = true
    this.input.setAttribute("aria-expanded", "false")
    this.activate(-1)
  }

  activate(index) {
    const items = this.items
    this.active = index
    items.forEach((item, i) => item.setAttribute("aria-selected", i === index))
    if (items[index]) {
      this.input.setAttribute("aria-activedescendant", items[index].id)
      items[index].scrollIntoView({ block: "nearest" })
    } else {
      this.input.removeAttribute("aria-activedescendant")
    }
  }

  navigate(event) {
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault()
      if (this.list.hidden) return this.open("")
      const count = this.items.length
      if (count === 0) return
      const step = event.key === "ArrowDown" ? 1 : -1
      this.activate(this.active < 0 ? (step > 0 ? 0 : count - 1) : (this.active + step + count) % count)
    } else if (event.key === "Enter" && !this.list.hidden) {
      event.preventDefault() // escolhe a opção em vez de enviar o formulário
      if (this.items[this.active]) this.choose(this.items[this.active].option)
    } else if (event.key === "Escape" && !this.list.hidden) {
      event.preventDefault()
      this.close()
      this.showSelected()
    }
  }

  choose(option) {
    this.selectTarget.value = option.value
    this.selectTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.close()
    this.showSelected()
  }

  // Campo apagado: nenhuma opção. Texto sem escolha: volta à opção atual.
  leave() {
    if (this.input.value.trim() === "" && this.blankOption) {
      this.choose(this.blankOption)
    } else {
      this.close()
      this.showSelected()
    }
  }

  showSelected() {
    const option = this.selectTarget.selectedOptions[0]
    this.input.value = option && option.value !== "" ? option.text : ""
  }

  get items() {
    return [...this.list.querySelectorAll("[role=option]")]
  }

  normalize(text) {
    return text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim()
  }
}
