module TabelasDePrecoHelper
  # Permanências usadas na simulação da página da tabela
  SIMULATION_MINUTES = [ 10, 15, 30, 60, 90, 120, 180, 240, 360, 720, 1440, 1500, 2880 ].freeze

  def price_simulation_minutes
    SIMULATION_MINUTES
  end
end
