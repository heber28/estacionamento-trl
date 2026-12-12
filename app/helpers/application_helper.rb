module ApplicationHelper
  # 15 -> "15 min", 60 -> "1h", 90 -> "1h30", 1440 -> "24h"
  def format_minutes(minutes)
    hours, mins = minutes.to_i.divmod(60)
    return "#{mins} min" if hours.zero?

    mins.zero? ? "#{hours}h" : format("%dh%02d", hours, mins)
  end
end
