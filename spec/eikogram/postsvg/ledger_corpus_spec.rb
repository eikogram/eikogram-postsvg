# frozen_string_literal: true

require "spec_helper"
require "rake"

load File.expand_path("../../../Rakefile", __dir__)

RSpec.describe LedgerCorpus do
  it "matches the pinned report for every corpus fixture" do
    expect(described_class.generate.b).to eq(File.binread(described_class::REPORT))
  end
end
