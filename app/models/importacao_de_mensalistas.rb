# Importa os mensalistas do sistema antigo. Pode ser repetida: quem já veio é
# atualizado pelo ID antigo, que também vira o código aqui, porque está impresso nos
# cartões de entrada dos clientes. Nunca apaga mensalistas nem muda os cadastrados só aqui.
#
# Tipos no sistema antigo: M (mensalista), F (funcionário, isento) e
# A (autorizado, isento se não tiver pagamento de mensalidade).
class ImportacaoDeMensalistas
  Cliente = Data.define(:id, :type, :active, :blocked, :name, :cpf, :phone, :mobile, :due)
  Veiculo = Data.define(:id, :customer_id, :plate, :model)
  Uso = Data.define(:customer_id, :last_used_on, :last_fee)

  OVERDUE_LIMIT = 60.days
  USAGE_WINDOW = 90.days

  # Listas de IDs antigos por motivo.
  attr_reader :created, :updated, :skipped, :problems, :notices

  def initialize(customers:, vehicles:, usage:, today: Date.current)
    @customers = customers
    @vehicles = vehicles.group_by(&:customer_id)
    @usage = usage.index_by(&:customer_id)
    @today = today
    @repeated_cpfs = repeated(customers.map { |c| Cpf.normalize(c.cpf) })
    owners = vehicles.map { |v| [ plate_of(v), v.customer_id ] }.uniq
    @shared_plates = repeated(owners.map(&:first))
    @created, @updated, @skipped = [], [], []
    @problems = Hash.new { |hash, key| hash[key] = [] }
    @notices = Hash.new { |hash, key| hash[key] = [] }
  end

  # Com `dry_run`, grava e desfaz tudo, para validar como na importação de verdade.
  def run(dry_run: false)
    Mensalista.transaction do
      @customers.each { |customer| import(customer) }
      raise ActiveRecord::Rollback if dry_run
    end
    self
  end

  private
    def import(old)
      record = Mensalista.find_by(legacy_id: old.id) || Mensalista.new(id: old.id, legacy_id: old.id)
      return skipped << old.id if record.new_record? && abandoned?(old)

      if record.new_record? && Mensalista.exists?(old.id)
        return problems["código já usado por mensalista cadastrado só neste sistema"] << old.id
      end

      plates = @vehicles.fetch(old.id, []).map { |v| plate_of(v) }
      return problems["placa também em outro mensalista"] << old.id if plates.intersect?(@shared_plates)

      assign(record, old)
      return problems["sem valor de mensalidade pago nos últimos 400 dias"] << old.id if !record.exempt? && record.monthly_fee.nil?

      is_new = record.new_record?
      if Mensalista.transaction(requires_new: true) { record.save }
        (is_new ? created : updated) << old.id
        notices["isento"] << old.id if record.exempt?
        notices["inativo"] << old.id unless record.active?
      else
        record.errors.details.each do |field, details|
          details.each { |detail| problems["#{field}: #{detail[:error]}"] |= [ old.id ] }
        end
      end
    end

    # Vencido há muito tempo e sem usar o estacionamento: provavelmente já saiu.
    def abandoned?(old)
      last_used = @usage[old.id]&.last_used_on
      old.due && old.due < @today - OVERDUE_LIMIT && (last_used.nil? || last_used < @today - USAGE_WINDOW)
    end

    def assign(record, old)
      last_fee = @usage[old.id]&.last_fee
      record.name = old.name
      record.cpf = usable_cpf(old) || record.cpf
      record.phone = old.phone.presence || old.mobile.presence || record.phone
      record.active = old.active == "A" && old.blocked != "S"
      record.exempt = old.type == "F" || (old.type == "A" && last_fee.nil?)
      record.monthly_fee = last_fee if last_fee
      assign_due_date(record, old)
      assign_vehicles(record, old)
    end

    # O vencimento antigo é até quando está pago: a próxima mensalidade vence nesse dia.
    # Depois do primeiro pagamento neste sistema, quem manda é o histórico daqui.
    def assign_due_date(record, old)
      return if old.due.nil? || (record.persisted? && record.payments.exists?)

      record.due_day = old.due.day
      record.started_on = old.due
    end

    def assign_vehicles(record, old)
      current = record.vehicles.index_by(&:plate)
      wanted = @vehicles.fetch(old.id, []).index_by { |v| plate_of(v) }
      current.each { |plate, vehicle| vehicle.mark_for_destruction unless wanted.key?(plate) }
      wanted.each do |plate, old_vehicle|
        vehicle = current[plate] || record.vehicles.build(plate: plate)
        vehicle.description = old_vehicle.model.presence || vehicle.description
      end
    end

    def usable_cpf(old)
      cpf = Cpf.normalize(old.cpf)
      return if cpf.empty?

      if !Cpf.valid?(cpf)
        notices["entra sem CPF: inválido"] << old.id
      elsif @repeated_cpfs.include?(cpf)
        notices["entra sem CPF: repetido"] << old.id
      else
        return cpf
      end
      nil
    end

    def plate_of(vehicle)
      VeiculoMensalista.normalize_value_for(:plate, vehicle.plate.to_s)
    end

    def repeated(values)
      values.compact_blank.tally.select { |_, count| count > 1 }.keys
    end
end
