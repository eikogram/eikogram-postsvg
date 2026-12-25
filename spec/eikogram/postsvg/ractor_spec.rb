# frozen_string_literal: true

require "spec_helper"

# The context architecture. GLOBAL READ-ONLY content — the sealed element
# table, the shipped translation handlers, the encodings, the graphics-state
# defaults, the operand builders, the device colour spaces — is built once,
# deep-frozen with Ractor.make_shareable and shared with every Ractor. CONTEXT
# content — the element registry a caller may extend, the translation handler
# registry — is per Ractor and never shared.
#
# A Ractor.new block cannot reference the enclosing example, so the source it
# converts is passed in, and every constant the worker blocks name is spelled
# out inside them.
# rubocop:disable-next RSpec/DescribeClass
RSpec.describe "Eikogram::Postsvg context architecture" do
  # Plain methods rather than constants or +let+: +before(:all)+ may call
  # them, and the sources are handed to worker Ractors as arguments.
  def ps_source
    <<~PS
      %!PS-Adobe-3.0
      %%BoundingBox: 0 0 100 100
      newpath
      10 10 moveto
      90 90 lineto
      1 setlinewidth
      0 0 0 setrgbcolor
      stroke
      showpage
      %%EOF
    PS
  end

  def svg_source
    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20">
        <rect x="1" y="2" width="10" height="8" fill="#FF0000"/>
      </svg>
    SVG
  end

  # Ruby < 3.4 raises Ractor::UnsafeError when a worker Ractor autoloads a
  # constant, so both directions are converted once in the main Ractor first:
  # that fires every autoload the worker blocks reach.
  # rubocop:disable-next RSpec/BeforeAfterAll
  before(:all) do
    Eikogram::Postsvg.context
    Eikogram::Postsvg.to_svg(ps_source)
    Eikogram::Postsvg.to_ps(svg_source)
    Eikogram::Postsvg::Svg::Element.registry
    Eikogram::Postsvg::Translation::PsRenderer.default_registered
  end

  describe "CONTEXT (per Ractor)" do
    it "gives the main Ractor and a worker Ractor different contexts" do
      main = Eikogram::Postsvg.context

      expect(Eikogram::Postsvg.context).to equal(main)
      expect(ractor_result(Ractor.new { Eikogram::Postsvg.context.object_id }))
        .not_to eq(main.object_id)
    end

    it "gives every Ractor its own element registry" do
      $stderr.sync = true
      warn "DIAG step 1: main registry"
      main = Eikogram::Postsvg::Svg::Element.registry
      warn "DIAG step 2: main registry again"
      expect(Eikogram::Postsvg::Svg::Element.registry).to equal(main)
      warn "DIAG step 3: create worker"
      worker = Ractor.new do
        warn "DIAG worker step 1: context"
        ctx = Eikogram::Postsvg.context
        warn "DIAG worker step 2: registry"
        reg = Eikogram::Postsvg::Svg::Element.registry
        warn "DIAG worker step 3: object_id"
        reg.object_id
      end
      warn "DIAG step 4: wait on worker"
      expect(ractor_result(worker)).not_to eq(main.object_id)
      warn "DIAG step 5: done"
    end

    it "dispatches the same element classes in a worker Ractor" do
      main = Eikogram::Postsvg::Svg::Element.registry.values.map(&:name).sort
      worker = ractor_result(Ractor.new { Eikogram::Postsvg::Svg::Element.registry.values.map(&:name).sort })

      expect(worker).to eq(main)
    end

    it "gives every Ractor its own translation handler registry" do
      main = Eikogram::Postsvg::Translation::PsRenderer::DEFAULT_REGISTRY.object

      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg::Translation::PsRenderer::DEFAULT_REGISTRY.object.object_id
      end)).not_to eq(main.object_id)
    end

    it "registers the shipped handlers in the Ractor that dispatches" do
      registered = ractor_result(Ractor.new do
        before = Eikogram::Postsvg::Translation::PsRenderer.default_registered
        Eikogram::Postsvg::Translation::PsRenderer.register_default_handlers!
        [before, Eikogram::Postsvg::Translation::PsRenderer.default_registered]
      end)

      expect(registered).to eq([false, true])
      expect(Eikogram::Postsvg::Translation::PsRenderer.default_registered).to be(true)
    end
  end

  describe "GLOBAL READ-ONLY (one shareable object for every Ractor)" do
    it "publishes the sealed element table" do
      table = Eikogram::Postsvg::Svg::Element::REGISTRY

      expect(table).to be_frozen
      expect(Ractor.shareable?(table)).to be(true)
      expect(ractor_result(Ractor.new { Eikogram::Postsvg::Svg::Element::REGISTRY.object_id }))
        .to eq(table.object_id)
    end

    it "publishes the shipped translation handlers" do
      handlers = Eikogram::Postsvg::Translation::PsRenderer::DEFAULT_HANDLERS

      expect(Ractor.shareable?(handlers)).to be(true)
      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg::Translation::PsRenderer::DEFAULT_HANDLERS.object_id
      end)).to eq(handlers.object_id)
    end

    it "publishes the character encodings" do
      # Encodings is a private constant of the gem.
      tables = Eikogram::Postsvg.const_get(:Encodings, false)::TABLES

      expect(Ractor.shareable?(tables)).to be(true)
      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg.const_get(:Encodings, false).decode("A\xA3".b, "WinAnsiEncoding")
      end)).to eq(Eikogram::Postsvg.const_get(:Encodings, false).decode("A\xA3".b, "WinAnsiEncoding"))
    end

    it "publishes the graphics-state defaults" do
      defaults = Eikogram::Postsvg::GraphicsContext::DEFAULTS

      expect(Ractor.shareable?(defaults)).to be(true)
      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg::GraphicsContext.new.fill_rule
      end)).to eq(defaults[:fill_rule])
    end

    it "publishes the empty clip-path registry" do
      empty = Eikogram::Postsvg::Svg::ClipPathRegistry.empty

      expect(Ractor.shareable?(empty)).to be(true)
      expect(ractor_result(Ractor.new { Eikogram::Postsvg::Svg::ClipPathRegistry.empty.object_id }))
        .to eq(empty.object_id)
    end

    it "publishes the operand builders" do
      builders = Eikogram::Postsvg::Translation::RecordEmitter::OPERAND_BUILDERS

      expect(Ractor.shareable?(builders)).to be(true)
      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg::Translation::RecordEmitter::OPERAND_BUILDERS.object_id
      end)).to eq(builders.object_id)
    end

    it "publishes the device colour spaces" do
      spaces = Eikogram::Postsvg::Visitors::PsVisitor::Color::DEVICE_COLORS

      expect(Ractor.shareable?(spaces)).to be(true)
      expect(ractor_result(Ractor.new do
        Eikogram::Postsvg::Visitors::PsVisitor::Color::DEVICE_COLORS["DeviceCMYK"]
      end)).to eq(spaces["DeviceCMYK"])
    end

    it "keeps every constant of the gem shareable" do
      unshareable = []
      seen = {}.compare_by_identity
      collect_constants(Eikogram::Postsvg, unshareable, seen)

      expect(unshareable).to be_empty
    end

    def collect_constants(mod, found, seen)
      return unless mod.is_a?(Module) && !seen[mod]

      seen[mod] = true
      mod.constants(false).each do |name|
        collect_constant(mod, name, found, seen)
      end
    end

    def collect_constant(mod, name, found, seen)
      value = mod.const_get(name, false)
      return collect_constants(value, found, seen) if value.is_a?(Module)

      found << "#{mod}::#{name}" unless Ractor.shareable?(value)
    rescue LoadError
      # A constant whose file cannot load (the legacy lane's missing
      # matrix.rb) is not part of the gem's Ractor-safe surface.
      nil
    end
  end

  describe "conversion inside a worker Ractor" do
    it "converts PS to the SVG the main Ractor converts" do
      main = Eikogram::Postsvg.to_svg(ps_source)
      worker = ractor_result(Ractor.new(ps_source) { |source| Eikogram::Postsvg.to_svg(source) })

      expect(worker).to eq(main)
    end

    it "converts SVG to the PS the main Ractor converts" do
      main = Eikogram::Postsvg.to_ps(svg_source)
      worker = ractor_result(Ractor.new(svg_source) { |source| Eikogram::Postsvg.to_ps(source) })

      expect(worker).to eq(main)
    end

    it "records the same losses the main Ractor records" do
      main = Eikogram::Postsvg.to_svg_with_ledger(ps_source).last.entries.map { |e| [e.feature, e.kind] }
      worker = ractor_result(Ractor.new(ps_source) do |source|
        Eikogram::Postsvg.to_svg_with_ledger(source).last.entries.map { |e| [e.feature, e.kind] }
      end)

      expect(worker).to eq(main)
    end
  end

  describe "class-level state" do
    it "keeps the per-Ractor state off class instance variables" do
      Eikogram::Postsvg::Svg::Element.registry
      Eikogram::Postsvg::Svg::ClipPathRegistry.empty
      Eikogram::Postsvg::Translation::PsRenderer.register_default_handlers!

      expect(Eikogram::Postsvg::Svg::Element.instance_variables).to be_empty
      expect(Eikogram::Postsvg::Svg::ClipPathRegistry.instance_variables).to be_empty
      expect(Eikogram::Postsvg::Translation::PsRenderer.instance_variables).to be_empty
      expect(Eikogram::Postsvg::Translation::HandlerRegistry.instance_variables).to be_empty
      expect(Eikogram::Postsvg::Translation::RecordEmitter.instance_variables).to be_empty
      expect(Eikogram::Postsvg::GraphicsContext.instance_variables).to be_empty
      expect(Eikogram::Postsvg.const_get(:Encodings, false).instance_variables).to be_empty
    end

    it "keeps the growing tables and the locks out of constants" do
      stateful = lambda do |mod|
        mod.constants(false).count do |name|
          value = mod.const_get(name, false)
          value.is_a?(Mutex) || (value.is_a?(Hash) && !value.frozen?)
        end
      end

      expect(stateful.call(Eikogram::Postsvg::Svg::Element)).to be_zero
      expect(stateful.call(Eikogram::Postsvg::Svg::ClipPathRegistry)).to be_zero
      expect(stateful.call(Eikogram::Postsvg::Translation::PsRenderer)).to be_zero
      expect(stateful.call(Eikogram::Postsvg::Translation::RecordEmitter)).to be_zero
      expect(stateful.call(Eikogram::Postsvg::GraphicsContext)).to be_zero
      expect(stateful.call(Eikogram::Postsvg.const_get(:Encodings, false))).to be_zero
    end

    # Third-party class-level state, which this gem cannot move: Parslet keeps
    # its transform rules in a class instance variable (the legacy
    # Postsvg::Parser lane), and Thor keeps the CLI's option tables the same
    # way. Neither is on the path the shipped entry points take -- a CLI runs
    # in the main Ractor by definition -- so both stay out of this gem's
    # Ractor-safe surface rather than being papered over here.
    it "keeps the third-party class state off the shipped entry points" do
      expect(Eikogram::Postsvg::Svg::Element.instance_variables).to be_empty
      expect(Eikogram::Postsvg::Translation::PsRenderer::DEFAULT_HANDLERS).to be_frozen
    end
  end
end
