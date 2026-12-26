# frozen_string_literal: true

require "eikogram-postscript"
require "parslet"
require "thor"
require "leptris"

module Eikogram
  module Postsvg
    autoload :VERSION, "eikogram/postsvg/version"

    # Per-Ractor state (see Context: Ractor safety)
    autoload :Context, "eikogram/postsvg/context"

    # ============================================================
    # Posts created and managed by the +eikogram-postscript+ gem.
    # ============================================================
    #
    # `eikogram-postscript` owns PS source parsing, the typed PS domain model,
    # and the PS source serializer. The `Postscript` namespace is the
    # canonical location; the aliases below keep existing user code
    # working during the transition (deprecated, will be removed at
    # postsvg 1.0).
    #
    # If you maintain postsvg, prefer `Eikogram::Postscript::*` in new code.

    Source       = Eikogram::Postscript::Source
    Model        = Eikogram::Postscript::Model
    Serializer   = Eikogram::Postscript::Serializer
    Matrix       = Eikogram::Postscript::Matrix
    Color        = Eikogram::Postscript::Color
    FormatNumber = Eikogram::Postscript::FormatNumber

    # ============================================================
    # Errors.
    # ============================================================
    #
    # `postsvg/errors` owns the whole hierarchy and is the ONLY file that
    # declares a Eikogram::Postsvg error: the PS-side names alias their +eikogram-postscript+
    # owners (whose superclass is fixed there), and the SVG-side classes are
    # defined in that file. Declaring any of them in a second place is what
    # made `Eikogram::Postsvg::Error` unloadable (`TypeError: superclass mismatch`).
    autoload :Error, "eikogram/postsvg/errors"
    autoload :ParseError, "eikogram/postsvg/errors"
    autoload :LexError, "eikogram/postsvg/errors"
    autoload :SyntaxError, "eikogram/postsvg/errors"
    autoload :RenderError, "eikogram/postsvg/errors"
    autoload :StackUnderflowError, "eikogram/postsvg/errors"
    autoload :UndefinedOperatorError, "eikogram/postsvg/errors"
    autoload :RecursionLimitError, "eikogram/postsvg/errors"
    autoload :SizeLimitError, "eikogram/postsvg/errors"
    autoload :SerializeError, "eikogram/postsvg/errors"
    autoload :TranslationError, "eikogram/postsvg/errors"
    autoload :UnsupportedElementError, "eikogram/postsvg/errors"
    autoload :UnresolvedReferenceError, "eikogram/postsvg/errors"
    autoload :LossError, "eikogram/postsvg/errors"
    autoload :ConversionError, "eikogram/postsvg/errors"
    autoload :UnsupportedOperatorError, "eikogram/postsvg/errors"
    autoload :ExitSignal, "eikogram/postsvg/errors"
    autoload :QuitSignal, "eikogram/postsvg/errors"

    # ============================================================
    # Rendering / SVG-side types owned by postsvg.
    # ============================================================
    autoload :Encodings, "eikogram/postsvg/encodings"
    private_constant :Encodings

    autoload :GraphicsContext, "eikogram/postsvg/graphics_context"
    autoload :GraphicsStack, "eikogram/postsvg/graphics_stack"
    autoload :PathBuilder, "eikogram/postsvg/path_builder"
    autoload :SvgBuilder, "eikogram/postsvg/svg_builder"
    autoload :Options, "eikogram/postsvg/options"
    autoload :FontMetrics, "eikogram/postsvg/font_metrics"
    autoload :Ledger, "eikogram/postsvg/ledger"
    autoload :Renderer, "eikogram/postsvg/renderer"
    autoload :Visitors, "eikogram/postsvg/visitors"
    autoload :Svg, "eikogram/postsvg/svg"
    autoload :Translation, "eikogram/postsvg/translation"
    autoload :CLI, "eikogram/postsvg/cli"
    autoload :Coverage, "eikogram/postsvg/coverage"

    # Legacy implementations retained on disk for reference. Not on the
    # public autoload path; require explicitly if needed:
    #   require "eikogram/postsvg/tokenizer"
    #   require "eikogram/postsvg/interpreter"
    #   require "eikogram/postsvg/parser"
    #   require "eikogram/postsvg/converter"
    #   require "eikogram/postsvg/svg_generator"
    #   require "eikogram/postsvg/graphics_state"
    #   require "eikogram/postsvg/colors"

    class << self
      # The context of the current Ractor: where per-Ractor state lives
      # (CONTEXT). Global read-only content -- the element and handler
      # tables, the encodings, the graphics-state defaults -- is not stored
      # here: it is deep-frozen with Ractor.make_shareable and shared with
      # every Ractor. See {Eikogram::Postsvg::Context}.
      def context
        Context.current
      end

      # PS/EPS source -> SVG string. With +strict: true+ the conversion
      # raises Eikogram::Postsvg::LossError instead of returning lossy output.
      def to_svg(source, **options)
        svg, ledger = to_svg_with_ledger(source, **options)
        enforce_strict(ledger, options)
        svg
      end

      # PS/EPS source -> SVG string and the ledger of every loss the
      # conversion recorded. +strict:+ is accepted and ignored here: the
      # ledger is returned for the caller to inspect.
      def to_svg_with_ledger(source, **options)
        program = Eikogram::Postscript::Source.parse(source)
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
      # +strict: true+ to raise Eikogram::Postsvg::LossError on any loss.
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
end
