# frozen_string_literal: true

require "spec_helper"
require "open3"

RSpec.describe Eikogram::Postsvg::Error do
  # Errors raised inside the postscript gem. The `Eikogram::Postsvg::*` names must
  # stay the very same classes: a Eikogram::Postsvg-owned class could never be an
  # ancestor of `Eikogram::Postscript::ParseError`, so `rescue Eikogram::Postsvg::ParseError`
  # would stop matching what conversion actually raises.
  let(:postscript_errors) do
    {
      ParseError: Eikogram::Postscript::ParseError,
      LexError: Eikogram::Postscript::LexError,
      SyntaxError: Eikogram::Postscript::SyntaxError,
      RenderError: Eikogram::Postscript::RenderError,
      StackUnderflowError: Eikogram::Postscript::StackUnderflowError,
      UndefinedOperatorError: Eikogram::Postscript::UndefinedOperatorError,
      RecursionLimitError: Eikogram::Postscript::RecursionLimitError,
      SizeLimitError: Eikogram::Postscript::SizeLimitError,
      SerializeError: Eikogram::Postscript::SerializeError,
      ExitSignal: Eikogram::Postscript::ExitSignal,
      QuitSignal: Eikogram::Postscript::QuitSignal,
    }
  end

  let(:svg_side_errors) do
    %i[TranslationError UnsupportedElementError UnresolvedReferenceError]
      .map { |name| Eikogram::Postsvg.const_get(name) }
  end

  let(:user_facing_errors) do
    postscript_errors.except(:ExitSignal, :QuitSignal).values + svg_side_errors
  end

  it "loads Eikogram::Postsvg::Error as a StandardError descendant" do
    expect(described_class < StandardError).to be(true)
  end

  it "makes every user-facing error descend from Eikogram::Postsvg::Error" do
    user_facing_errors.each do |error|
      expect(error < described_class).to be(true), "#{error} is not a #{described_class}"
    end
  end

  it "names the postscript-owned errors by their own classes" do
    postscript_errors.each do |name, owner|
      expect(Eikogram::Postsvg.const_get(name)).to equal(owner)
    end
  end

  it "keeps the legacy aliases pointing at the errors they alias" do
    expect(Eikogram::Postsvg::ConversionError).to equal(Eikogram::Postsvg::RenderError)
    expect(Eikogram::Postsvg::UnsupportedOperatorError).to equal(Eikogram::Postsvg::UndefinedOperatorError)
  end

  it "raises Eikogram::Postsvg::ParseError for unparseable PostScript" do
    expect { Eikogram::Postsvg.to_svg("%%BoundingBox: 0 0 10 10\n{{{") }
      .to raise_error(Eikogram::Postsvg::ParseError)
  end

  it "raises Eikogram::Postsvg::TranslationError for an SVG document with no root" do
    expect { Eikogram::Postsvg.to_ps("<!-- no root element -->") }
      .to raise_error(Eikogram::Postsvg::TranslationError, "no root element in SVG")
  end

  it "catches a failure from either direction with a single rescue" do
    caught = [
      caught_by_base_error { Eikogram::Postsvg.to_svg("%%BoundingBox: 0 0 10 10\n{{{") },
      caught_by_base_error { Eikogram::Postsvg.to_ps("<!-- no root element -->") },
    ]

    expect(caught).to all(be_a(described_class))
    expect(caught.map(&:class)).to eq([Eikogram::Postsvg::SyntaxError, Eikogram::Postsvg::TranslationError])
  end

  # Runs +block+ and returns the exception a `rescue Eikogram::Postsvg::Error`
  # clause sees, so the spec exercises the clause downstream code uses.
  def caught_by_base_error
    yield
    nil
  rescue Eikogram::Postsvg::Error => e
    e
  end

  describe "in a fresh Ruby process" do
    let(:lib_dir) { File.expand_path("../../../lib", __dir__) }

    def run_ruby(script)
      Open3.capture3(Gem.ruby, "-I", lib_dir, "-e", script)
    end

    it "rescues Eikogram::Postsvg::Error after require 'eikogram/postsvg'" do
      stdout, _stderr, status = run_ruby(<<~RUBY)
        require "eikogram/postsvg"
        begin
          Eikogram::Postsvg.to_svg("%%BoundingBox: 0 0 10 10\\n{{{")
        rescue Eikogram::Postsvg::Error
          puts "rescued"
        end
      RUBY

      expect(status.success?).to be(true)
      expect(stdout).to eq("rescued\n")
    end

    it "defines Eikogram::Postsvg::Error after a standalone require" do
      stdout, _stderr, status = run_ruby(<<~RUBY)
        require "eikogram/postsvg/errors"
        print Eikogram::Postsvg::Error < StandardError
      RUBY

      expect(status.success?).to be(true)
      expect(stdout).to eq("true")
    end
  end
end
