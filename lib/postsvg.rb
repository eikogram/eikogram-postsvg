# frozen_string_literal: true

require "postscript"
require "parslet"
require "thor"
require "leptris"

module Postsvg
  autoload :VERSION, "postsvg/version"

  # ============================================================
  # Posts created and managed by the +postscript+ gem.
  # ============================================================
  #
  # `postscript` owns PS source parsing, the typed PS domain model,
  # and the PS source serializer. The `Postscript` namespace is the
  # canonical location; the aliases below keep existing user code
  # working during the transition (deprecated, will be removed at
  # postsvg 1.0).
  #
  # If you maintain postsvg, prefer `Postscript::*` in new code.

  Source       = Postscript::Source
  Model        = Postscript::Model
  Serializer   = Postscript::Serializer
  Matrix       = Postscript::Matrix
  Color        = Postscript::Color
  FormatNumber = Postscript::FormatNumber

  # ============================================================
  # Errors.
  # ============================================================
  #
  # `postsvg/errors` owns the whole hierarchy and is the ONLY file that
  # declares a Postsvg error: the PS-side names alias their +postscript+
  # owners (whose superclass is fixed there), and the SVG-side classes are
  # defined in that file. Declaring any of them in a second place is what
  # made `Postsvg::Error` unloadable (`TypeError: superclass mismatch`).
  autoload :Error, "postsvg/errors"
  autoload :ParseError, "postsvg/errors"
  autoload :LexError, "postsvg/errors"
  autoload :SyntaxError, "postsvg/errors"
  autoload :RenderError, "postsvg/errors"
  autoload :StackUnderflowError, "postsvg/errors"
  autoload :UndefinedOperatorError, "postsvg/errors"
  autoload :RecursionLimitError, "postsvg/errors"
  autoload :SizeLimitError, "postsvg/errors"
  autoload :SerializeError, "postsvg/errors"
  autoload :TranslationError, "postsvg/errors"
  autoload :UnsupportedElementError, "postsvg/errors"
  autoload :UnresolvedReferenceError, "postsvg/errors"
  autoload :LossError, "postsvg/errors"
  autoload :ConversionError, "postsvg/errors"
  autoload :UnsupportedOperatorError, "postsvg/errors"
  autoload :ExitSignal, "postsvg/errors"
  autoload :QuitSignal, "postsvg/errors"

  # ============================================================
  # Rendering / SVG-side types owned by postsvg.
  # ============================================================
  autoload :Encodings, "postsvg/encodings"
  private_constant :Encodings

  autoload :GraphicsContext, "postsvg/graphics_context"
  autoload :GraphicsStack, "postsvg/graphics_stack"
  autoload :PathBuilder, "postsvg/path_builder"
  autoload :SvgBuilder, "postsvg/svg_builder"
  autoload :Options, "postsvg/options"
  autoload :FontMetrics, "postsvg/font_metrics"
  autoload :Ledger, "postsvg/ledger"
  autoload :Renderer, "postsvg/renderer"
  autoload :Visitors, "postsvg/visitors"
  autoload :Svg, "postsvg/svg"
  autoload :Translation, "postsvg/translation"
  autoload :CLI, "postsvg/cli"
  autoload :Coverage, "postsvg/coverage"

  # Legacy implementations retained on disk for reference. Not on the
  # public autoload path; require explicitly if needed:
  #   require "postsvg/tokenizer"
  #   require "postsvg/interpreter"
  #   require "postsvg/parser"
  #   require "postsvg/converter"
  #   require "postsvg/svg_generator"
  #   require "postsvg/graphics_state"
  #   require "postsvg/colors"

  class << self
    # PS/EPS source -> SVG string. With +strict: true+ the conversion
    # raises Postsvg::LossError instead of returning lossy output.
    def to_svg(source, **options)
      svg, ledger = to_svg_with_ledger(source, **options)
      enforce_strict(ledger, options)
      svg
    end

    # PS/EPS source -> SVG string and the ledger of every loss the
    # conversion recorded. +strict:+ is accepted and ignored here: the
    # ledger is returned for the caller to inspect.
    def to_svg_with_ledger(source, **options)
      program = Postscript::Source.parse(source)
      Renderer.call_with_ledger(program, Options.new(**conversion_options(options)))
    end

    # PS/EPS file -> SVG string. Writes to +output_path+ if given;
    # returns the SVG string either way.
    def to_svg_file(input_path, output_path = nil, **options)
      svg = to_svg(File.read(input_path), **options)
      File.write(output_path, svg) if output_path
      svg
    end

    # SVG string -> PS source. Pass +eps: true+ for EPS output and
    # +strict: true+ to raise Postsvg::LossError on any loss.
    def to_ps(svg_string, eps: false, **options)
      ps, ledger = to_ps_with_ledger(svg_string, eps: eps, **options)
      enforce_strict(ledger, options)
      ps
    end

    # SVG string -> PS source and the ledger of every loss the
    # translation recorded. +strict:+ is accepted and ignored here: the
    # ledger is returned for the caller to inspect.
    def to_ps_with_ledger(svg_string, eps: false, **options)
      document = Svg::Parser.call(svg_string)
      program, ledger = Translation::PsRenderer.call_with_ledger(document, eps: eps)
      [Serializer.call(program, eps: eps, **conversion_options(options)), ledger]
    end

    # SVG string -> EPS source.
    def to_eps(svg_string, **options)
      to_ps(svg_string, eps: true, **options)
    end

    # SVG string -> EPS source and the ledger of recorded losses.
    def to_eps_with_ledger(svg_string, **options)
      to_ps_with_ledger(svg_string, eps: true, **options)
    end

    # SVG file -> PS source. Writes to +output_path+ if given.
    def to_ps_file(input_path, output_path = nil, eps: false, **options)
      ps = to_ps(File.read(input_path), eps: eps, **options)
      File.write(output_path, ps) if output_path
      ps
    end

    # Backwards-compatible aliases. Pre-0.2 the only direction was
    # PS -> SVG; existing callers used +convert+ / +convert_file+.
    alias convert to_svg
    alias convert_file to_svg_file
    alias convert_with_ledger to_svg_with_ledger

    private

    # +strict+ is a policy about the result, not a conversion parameter,
    # so it never reaches Options or the Serializer.
    def conversion_options(options)
      options.except(:strict)
    end

    def enforce_strict(ledger, options)
      return unless options[:strict]
      return if ledger.empty?

      raise LossError, ledger
    end
  end
end
