# frozen_string_literal: true

require "spec_helper"

RSpec.describe Eikogram::Postsvg::Visitors::PsVisitor do
  # Stands in for an operator a newer postscript release registers.
  let(:operator_class) { Struct.new(:keyword) }
  let(:visitor) { described_class.new(builder: Eikogram::Postsvg::SvgBuilder.new) }

  %w[shfill setcolorspace setcolor setpattern].each do |keyword|
    it "records #{keyword} as dropped when dispatched" do
      visitor.dispatch(:"visit_#{keyword}", operator_class.new(keyword), nil)

      expect(visitor.ledger.entries.map { |e| [e.feature, e.kind] })
        .to eq([[keyword, :dropped]])
    end
  end

  it "falls back to the unhandled-operator ledger entry for a visitor method that does not exist" do
    visitor.dispatch(:visit_futureop, operator_class.new("futureop"), nil)

    expect(visitor.ledger.entries.map { |e| [e.feature, e.kind, e.detail] })
      .to eq([["futureop", :dropped, "unhandled operator"]])
  end
end
