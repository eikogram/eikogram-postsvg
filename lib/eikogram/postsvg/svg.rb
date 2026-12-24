# frozen_string_literal: true

module Eikogram
  module Postsvg
    # SVG domain model. Built once from a leptris-parsed document;
    # consumed by the Translation layer (SVG -> PS).
    #
    # Svg::* value objects know nothing about PostScript. Their job is
    # to present SVG semantics in a typed, immutable form.
    module Svg
      autoload :Element, "eikogram/postsvg/svg/element"
      autoload :OpenElement, "eikogram/postsvg/svg/element"
      autoload :Document, "eikogram/postsvg/svg/document"
      autoload :Parser, "eikogram/postsvg/svg/parser"
      autoload :AttributeParser, "eikogram/postsvg/svg/attribute_parser"
      autoload :Paint, "eikogram/postsvg/svg/paint"
      autoload :Stroke, "eikogram/postsvg/svg/stroke"
      autoload :TransformList, "eikogram/postsvg/svg/transform_list"
      autoload :PathData, "eikogram/postsvg/svg/path_data"
      autoload :ClipPathRegistry, "eikogram/postsvg/svg/clip_path_registry"
      autoload :Elements, "eikogram/postsvg/svg/elements"
    end
  end
end

# Loading the element catalogue here, rather than when the parser first
# runs, is what lets Svg::Element seal its registry at require time.
require "eikogram/postsvg/svg/elements"
