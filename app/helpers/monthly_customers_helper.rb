module MonthlyCustomersHelper
  # "ABC1234" -> "ABC-1234"; placas Mercosul ficam como estão
  def format_plate(plate)
    plate.to_s.match?(/\A[A-Z]{3}\d{4}\z/) ? "#{plate[0, 3]}-#{plate[3..]}" : plate
  end
end
