# frozen_string_literal: true

require "spec_helper"

RSpec.describe Eikogram::Postsvg::Visitors::PsVisitor::Shading do # rubocop:disable RSpec/SpecFilePathFormat
  let(:fill) { "newpath 0 0 moveto 20 0 lineto 20 20 lineto closepath fill" }
  let(:axial) do
    <<~PS
      << /ShadingType 2 /ColorSpace /DeviceRGB /Coords [0 0 100 0] /Extend [true true]
         /Function << /FunctionType 2 /C0 [1 0 0] /C1 [0 0 1] /N 1 >> >>
    PS
  end
  let(:radial) do
    <<~PS
      << /ShadingType 3 /ColorSpace [/Indexed /DeviceRGB 1 <00ff00ff00ff>]
         /Coords [50 50 0 50 50 50]
         /Function << /FunctionType 2 /C0 [0] /C1 [1] /N 1 >> >>
    PS
  end

  def render(source)
    program = Eikogram::Postscript::Source.parse("%!PS\n%%BoundingBox: 0 0 100 100\n#{source}")
    Eikogram::Postsvg::Renderer.call_with_ledger(program)
  end

  it "shares an axial gradient between shfill and a shading pattern" do
    source = "#{axial} shfill << /PatternType 2 /Shading #{axial} >> setpattern #{fill}"
    svg, ledger = render(source)

    expect(svg).to eq(render(source).first)
    expect(svg.scan("<linearGradient").size).to eq(1)
    expect(svg).to include('<linearGradient id="grad1"', 'offset="0" stop-color="#ff0000"',
                           'offset="1" stop-color="#0000ff"')
    expect(svg.scan('fill="url(#grad1)"').size).to eq(2)
    expect(ledger.entries).to be_empty
  end

  it "resolves radial stops through the Indexed palette and reuses the gradient" do
    source = "#{radial} shfill " * 2
    svg, ledger = render(source)

    expect(svg).to eq(render(source).first)
    expect(svg.scan("<radialGradient").size).to eq(1)
    expect(svg).to include('<radialGradient id="grad1"', 'offset="0" stop-color="#00ff00"',
                           'offset="1" stop-color="#ff00ff"')
    expect(svg.scan('fill="url(#grad1)"').size).to eq(2)
    expect(ledger.entries).to be_empty
  end

  it "paints the page without consuming the current path or changing its paint" do
    svg, = render(<<~PS)
      0.5 setgray newpath 5 5 moveto 10 5 lineto 10 10 lineto closepath
      #{axial} shfill fill
    PS

    expect(svg).to include('d="M 0 0 L 100 0 L 100 100 L 0 100 Z" fill="url(#grad1)"',
                           'd="M 5 5 L 10 5 L 10 10 Z" fill="#808080"')
  end

  it "consumes runtime dictionaries through both unknown operator routes" do
    builder = Eikogram::Postsvg::SvgBuilder.new
    builder.open_svg(viewbox: "0 0 100 100", width: 100, height: 100)
    visitor = Eikogram::Postsvg::Visitors::PsVisitor.new(builder: builder)
    shading = Eikogram::Postscript::Source.parse(axial).body.first
    visitor.stack.push(42, { "PatternType" => 2, "Shading" => shading }, shading)
    %w[shfill setpattern].each do |keyword|
      Eikogram::Postscript::Model::UnknownOperator.new(keyword: keyword).accept(visitor, nil)
    end
    builder.close_svg

    expect(visitor.stack).to eq([42])
    expect(visitor.graphics.current.fill_color).to eq("url(#grad1)")
    expect(builder.to_s).to include('fill="url(#grad1)"')
    expect(visitor.ledger.entries).to be_empty
  end

  [1, 4, 5, 6, 7].each do |type|
    it "drops shading type #{type} and paints its first stop" do
      svg, ledger = render(<<~PS)
        << /ShadingType #{type} /ColorSpace /DeviceRGB
           /Function << /FunctionType 2 /C0 [0 0.5 1] /C1 [1 0 0] /N 1 >> >> shfill
      PS

      expect(svg).to include('fill="#0080ff"')
      expect(ledger.entries).to contain_exactly(
        have_attributes(feature: "shfill", kind: :dropped, detail: a_string_including("shading type #{type}")),
      )
    end
  end

  it "drops a colored tiling pattern and keeps the previous flat color" do
    svg, ledger = render("0.5 setgray << /PatternType 1 /PaintType 1 >> setpattern #{fill}")

    expect(svg).to include('fill="#808080"')
    expect(ledger.entries).to contain_exactly(
      have_attributes(feature: "setpattern", kind: :dropped, detail: a_string_including("PatternType 1")),
    )
  end

  it "uses black when a mesh has no first stop and the current paint is a gradient" do
    svg, ledger = render(<<~PS)
      << /PatternType 2 /Shading #{axial} >> setpattern
      << /ShadingType 4 /ColorSpace /DeviceRGB >> shfill
    PS

    expect(svg).to include('fill="#000000"')
    expect(ledger.entries).to contain_exactly(
      have_attributes(kind: :dropped, detail: a_string_including("shading type 4", "black")),
    )
  end

  it "drops an uncolored tiling pattern and uses the supplied base components" do
    svg, ledger = render(<<~PS)
      [/Pattern /DeviceRGB] setcolorspace
      0 1 2 div 1 << /PatternType 1 /PaintType 2 >> setcolor #{fill}
    PS

    expect(svg).to include('fill="#0080ff"')
    expect(ledger.entries).to contain_exactly(
      have_attributes(kind: :dropped, detail: a_string_including("PatternType 1")),
    )
  end
end
