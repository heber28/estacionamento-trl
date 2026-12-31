# Busca sem diferenciar maiúsculas e acentos: cada palavra digitada precisa
# aparecer no texto ("jose sil" acha "José da Silva").
module BuscaPorTexto
  def self.matches?(text, query)
    text_key = key(text)
    key(query).split.all? { |word| text_key.include?(word) }
  end

  def self.key(text)
    ActiveSupport::Inflector.transliterate(text.to_s).downcase
  end
end
