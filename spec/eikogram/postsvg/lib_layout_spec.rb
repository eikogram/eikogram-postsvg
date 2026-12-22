# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Library layout" do # rubocop:disable RSpec/DescribeClass
  let(:lib) { File.expand_path("../../../lib", __dir__) }

  it "ships only the Eikogram::Postsvg tree and its gem-name entry point" do
    files = Dir.glob("**/*.rb", base: lib).sort
    stray = files.reject { |path| path == "eikogram-postsvg.rb" || path.start_with?("eikogram/") }

    expect(stray).to be_empty
  end

  it "defines Coverage once, under Eikogram::Postsvg" do
    definitions = Dir.glob("**/coverage.rb", base: lib)

    expect(definitions).to eq(["eikogram/postsvg/coverage.rb"])
  end
end
