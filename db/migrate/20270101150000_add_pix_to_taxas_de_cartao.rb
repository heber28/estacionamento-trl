class AddPixToTaxasDeCartao < ActiveRecord::Migration[8.1]
  PIX = 3

  class Taxa < ActiveRecord::Base
    self.table_name = "taxas_de_cartao"
  end

  # O Pix cai na conta no dia útil seguinte, sem taxa
  def up
    Taxa.create_with(percentual: 0, dias_para_credito: 1).find_or_create_by!(forma_pagamento: PIX)
  end

  def down
    Taxa.where(forma_pagamento: PIX).delete_all
  end
end
