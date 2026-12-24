# frozen_string_literal: true

require "yaml"

module Eikogram
  module Postsvg
    # Measured conversion surface: which PostScript operators the PS -> SVG
    # visitor handles, which DSC comments the renderer reads, and which SVG
    # elements the SVG -> PS translation has a handler for.
    #
    # Derived from the live registries, so adding a +visit_*+ method or an
    # element handler changes the report.
    class Coverage
      # Keywords with no registered operator class that
      # PsVisitor#visit_unknown interprets instead of dropping, mapped to
      # the public visitor method that handles them. The encoding names
      # (see #encoding_routes) are added beside these; they are keywords
      # in the report, not PLRM operators.
      UNKNOWN_ROUTES = {
        "where" => :visit_where,
        "languagelevel" => :visit_languagelevel,
        "array" => :visit_new_array,
        "definefont" => :visit_unknown,
      }.freeze

      # DSC comments Renderer#compute_viewbox reads from the program header.
      DSC_COMMENTS = ["%%BoundingBox", "%%HiResBoundingBox"].freeze

      def initialize(visitor_class: Visitors::PsVisitor,
                     registry: Translation::PsRenderer.default_registry)
        @visitor_class = visitor_class
        @registry = registry
      end

      def to_h
        {
          "dsc_comments" => { "read" => DSC_COMMENTS.sort, "total" => DSC_COMMENTS.size },
          "ps_operators" => category("keywords", ps_operators),
          "svg_elements" => category("tags", svg_elements),
        }
      end

      def to_yaml
        YAML.dump(to_h)
      end

      # Keyword -> handling visitor method name, or nil when unhandled.
      def ps_operators
        Model::Operators.load_all!
        routes = Model::Operators.keywords.to_h do |keyword|
          [keyword, :"visit_#{Model::Operators[keyword].allocate.visit_name}"]
        end
        routes.merge!(UNKNOWN_ROUTES.except(*routes.keys))
        routes.merge!(encoding_routes.except(*routes.keys))
        routes.transform_values { |name| handled_by(name) }
      end

      # SVG tag -> handler class name, or nil when no handler is registered.
      def svg_elements
        Svg::Elements.load_all!
        Svg::Element.registry.transform_values do |element_class|
          @registry.handler_for(element_class.allocate)&.name
        end
      end

      private

      # Encoding names visit_unknown pushes while a font dictionary is built
      # (ISOLatin1Encoding, StandardEncoding, WinAnsiEncoding). They are not
      # PLRM operators; they count toward the ps_operators totals as keywords.
      def encoding_routes
        Encodings::TABLES.keys.to_h { |name| [name, :visit_unknown] }
      end

      def handled_by(method_name)
        method_name.to_s if @visitor_class.public_method_defined?(method_name)
      end

      def category(key, entries)
        sorted = entries.sort.to_h
        {
          "handled" => sorted.values.compact.size,
          "total" => sorted.size,
          key => sorted,
        }
      end
    end
  end
end
