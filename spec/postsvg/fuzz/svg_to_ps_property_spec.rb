# frozen_string_literal: true

require "spec_helper"
require "timeout"

RSpec.describe "seeded SVG to PS properties" do # rubocop:disable RSpec/DescribeClass
  around do |example|
    Timeout.timeout(15) { example.run }
  end

  # Returns the PS from both entry points, or the typed errors they raised.
  # Any non-Postsvg::Error propagates; the seed and source are printed first.
  def convert(svg, label)
    %i[to_ps to_ps_with_ledger].map do |entry|
      result = begin
        Postsvg.public_send(entry, svg)
      rescue Postsvg::Error => e
        next e
      end
      if entry == :to_ps_with_ledger
        expect(result.last).to be_a(Postsvg::Ledger)
        result = result.first
      end
      expect(result).to be_a(String).and include("%!PS")
      result
    ensure
      warn "#{entry} #{label} source=#{svg.inspect}" if $!
    end
  end

  # Replay with: bundle exec rspec spec/postsvg/fuzz/svg_to_ps_property_spec.rb -e 'with seed=7 '
  (0...20).each do |seed|
    context "with seed=#{seed}" do
      let(:svg) { Fuzz::SvgDocumentGenerator.call(seed: seed) }
      let(:malformed) { Fuzz::SvgDocumentGenerator.call(seed: seed, malformed: true) }

      it "replays the same document" do
        expect(Fuzz::SvgDocumentGenerator.call(seed: seed)).to eq(svg)
      end

      it "returns PostScript or a typed error for valid input" do
        expect(convert(svg, "seed=#{seed}")).to all(be_a(String).or(be_a(Postsvg::Error)))
      end

      it "emits byte-identical PostScript on repeated calls" do
        first = convert(svg, "seed=#{seed}").first
        skip "typed error: #{first.message}" if first.is_a?(Postsvg::Error)
        expect(convert(svg, "seed=#{seed} replay").first.b).to eq(first.b)
      end

      it "has an empty model diff" do
        expect(RoundTrip::Harness.call(svg)).to be_empty
      end

      it "returns PostScript or a typed error for malformed input" do
        if (seed % 6) == 4
          pending("seed=#{seed}: odd polygon/polyline coordinates pass nil to a PostScript number (TypeError)")
        end
        expect(convert(malformed, "seed=#{seed} malformed")).to all(be_a(String).or(be_a(Postsvg::Error)))
      end
    end
  end
end
