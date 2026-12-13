module BarcodeHelper
  # SVG com o código de barras Code 128 dos dígitos. A largura impressa vem
  # do CSS; o viewBox mantém a proporção das barras.
  def code128_svg(digits, height: 40, **options)
    x = Code128::QUIET_ZONE
    bars = []
    Code128.modules(digits).each_with_index do |width, index|
      bars << tag.rect(x: x, y: 0, width: width, height: height) if index.even?
      x += width
    end
    total = x + Code128::QUIET_ZONE

    tag.svg(safe_join(bars), xmlns: "http://www.w3.org/2000/svg", viewBox: "0 0 #{total} #{height}",
      preserveAspectRatio: "none", "shape-rendering": "crispEdges", role: "img", **options)
  end
end
