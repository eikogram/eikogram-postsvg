# frozen_string_literal: true

require "spec_helper"
require "open3"

RSpec.describe Postsvg::Error do
  # Errors raised inside the postscript gem. The `Postsvg::*` names must
  # stay the very same classes: a Postsvg-owned class could never be an
  # ancestor of `Postscript::ParseError`, so `rescue Postsvg::ParseError`
  # would stop matching what conversion actually raises.
  let(:postscript_errors) do
    {
      ParseError: Postscript::ParseError,
      LexError: Postscript::LexError,
      SyntaxError: Postscript::SyntaxError,
      RenderError: Postscript::RenderError,
      StackUnderflowError: Postscript::StackUnderflowError,
      UndefinedOperatorError: Postscript::UndefinedOperatorError,
      RecursionLimitError: Postscript::RecursionLimitError,
      SizeLimitError: Postscript::SizeLimitError,
      SerializeError: Postscript::SerializeError,
      ExitSignal: Postscript::ExitSignal,
      QuitSignal: Postscript::QuitSignal,
    }
  end

  let(:svg_side_errors) do
    %i[TranslationError UnsupportedElementError UnresolvedReferenceError]
      .map { |name| Postsvg.const_get(name) }
  end

  let(:user_facing_errors) do
    postscript_errors.except(:ExitSignal, :QuitSignal).values + svg_side_errors
  end

  it "loads Postsvg::Error as a StandardError descendant" do
    expect(described_class < StandardError).to be(true)
  end

  it "makes every user-facing error descend from Postsvg::Error" do
    user_facing_errors.each do |error|
      expect(error < described_class).to be(true), "#{error} is not a #{described_class}"
    end
  end

  it "names the postscript-owned errors by their own classes" do
    postscript_errors.each do |name, owner|
      expect(Postsvg.const_get(name)).to equal(owner)
    end
  end

  it "keeps the legacy aliases pointing at the errors they alias" do
    expect(Postsvg::ConversionError).to equal(Postsvg::RenderError)
    expect(Postsvg::UnsupportedOperatorError).to equal(Postsvg::UndefinedOperatorError)
  end

  it "raises Postsvg::ParseError for unparseable PostScript" do
    expect { Postsvg.to_svg("%%BoundingBox: 0 0 10 10\n{{{") }
      .to raise_error(Postsvg::ParseError)
  end

  it "raises Postsvg::TranslationError for an SVG document with no root" do
    expect { Postsvg.to_ps("<!-- no root element -->") }
      .to raise_error(Postsvg::TranslationError, "no root element in SVG")
  end

  it "catches a failure from either direction with a single rescue" do
    caught = [
      caught_by_base_error { Postsvg.to_svg("%%BoundingBox: 0 0 10 10\n{{{") },
      caught_by_base_error { Postsvg.to_ps("<!-- no root element -->") },
    ]

    expect(caught).to all(be_a(described_class))
    expect(caught.map(&:class)).to eq([Postsvg::SyntaxError, Postsvg::TranslationError])
  end

  # Runs +block+ and returns the exception a `rescue Postsvg::Error`
  # clause sees, so the spec exercises the clause downstream code uses.
  def caught_by_base_error
    yield
    nil
  rescue Postsvg::Error => e
    e
  end

  describe "in a fresh Ruby process" do
    let(:lib_dir) { File.expand_path("../lib", __dir__) }

    def run_ruby(script)
      Open3.capture2e(Gem.ruby, "-I", lib_dir, "-e", script)
    end

    it "rescues Postsvg::Error after require 'postsvg'" do
      output, status = run_ruby(<<~RUBY)
        require "postsvg"
        begin
          Postsvg.to_svg("%%BoundingBox: 0 0 10 10\\n{{{")
        rescue Postsvg::Error
          puts "rescued"
        end
      RUBY

      expect(status.success?).to be(true)
      expect(output).to eq("rescued\n")
    end

    it "defines Postsvg::Error after a standalone require" do
      output, status = run_ruby(<<~RUBY)
        require "postsvg/errors"
        print Postsvg::Error < StandardError
      RUBY

      expect(status.success?).to be(true)
      expect(output).to eq("true")
    end
  end
end
