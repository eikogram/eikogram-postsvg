# frozen_string_literal: true

require "postscript"

module Eikogram
  module Postsvg
    # Base class for every Eikogram::Postsvg error. rescue this to catch anything
    # Eikogram::Postsvg raises.
    #
    # This is the +postscript+ base error itself, not a Eikogram::Postsvg-owned
    # subclass: the PS-side errors below are raised inside the
    # +postscript+ gem, so their class is fixed there. A Eikogram::Postsvg subclass
    # could never be an ancestor of +Postscript::ParseError+, and
    # `rescue Eikogram::Postsvg::Error` has to catch parse and render failures.
    Error = Postscript::Error

    # ============================================================
    # PS-side errors, owned by the +postscript+ gem.
    # ============================================================
    #
    # Aliases keep `Eikogram::Postsvg::*` rescue clauses working during the
    # transition (deprecated, will be removed at postsvg 1.0). If you
    # maintain postsvg, prefer `Postscript::*` in new code.

    # Lexing or parsing failed. Carries +source_position+ when known.
    ParseError = Postscript::ParseError
    # Lexer hit a character or construct it could not consume.
    LexError = Postscript::LexError
    # Tokens did not form a valid PostScript program (unbalanced braces,
    # missing operands, malformed literal).
    SyntaxError = Postscript::SyntaxError
    # PS -> SVG execution failed. Carries +operator_name+ when known.
    RenderError = Postscript::RenderError
    # An operator tried to pop more values than the stack held.
    StackUnderflowError = Postscript::StackUnderflowError
    # An operator referenced a name that has no definition in any
    # active dictionary.
    UndefinedOperatorError = Postscript::UndefinedOperatorError
    # A procedure invocation chain exceeded the depth limit.
    RecursionLimitError = Postscript::RecursionLimitError
    # Output exceeded the configured byte limit.
    SizeLimitError = Postscript::SizeLimitError
    # Model -> PS source serialization failed.
    SerializeError = Postscript::SerializeError
    # Internal control-flow signals used by the visitor to unwind loops
    # and stop program execution. These are NOT user-facing errors — they
    # are caught by the Renderer.
    ExitSignal = Postscript::ExitSignal
    QuitSignal = Postscript::QuitSignal

    # ============================================================
    # Errors that originate in the SVG side (kept here, not in
    # postscript).
    # ============================================================

    # SVG -> PS translation failed. Carries +element_name+ when known.
    class TranslationError < Error
      attr_reader :element_name

      def initialize(message, element_name: nil)
        @element_name = element_name
        super(message)
      end
    end

    # Encountered an SVG element type with no registered handler.
    class UnsupportedElementError < TranslationError; end

    # A reference (clip-path, gradient, pattern) could not be resolved.
    class UnresolvedReferenceError < TranslationError; end

    # Strict mode: the conversion recorded at least one loss and the caller
    # asked not to accept degraded output. +ledger+ holds the losses that
    # triggered the failure.
    class LossError < Error
      attr_reader :ledger

      def initialize(ledger)
        @ledger = ledger
        super("strict mode: conversion recorded #{ledger.size} " \
              "#{ledger.size == 1 ? 'loss' : 'losses'} " \
              "(#{ledger.summary_text})")
      end
    end

    # Legacy aliases kept so older rescue clauses still match.
    ConversionError = RenderError
    UnsupportedOperatorError = UndefinedOperatorError
  end
end
