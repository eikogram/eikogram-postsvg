# frozen_string_literal: true

module Eikogram
  module Postsvg
    module Svg
      # Element subclass catalogue. Each subclass is registered with its
      # SVG tag name, and svg.rb loads every one of them at require time --
      # the registry a Ractor dispatches through has to be seeded from a
      # table that is already complete (see Svg::Element). +load_all!+ keeps
      # its name: the autoloads it used to force have all fired by then.
      module Elements
        autoload :Svg, "eikogram/postsvg/svg/elements/svg"
        autoload :Group, "eikogram/postsvg/svg/elements/group"
        autoload :Path, "eikogram/postsvg/svg/elements/path"
        autoload :Rect, "eikogram/postsvg/svg/elements/rect"
        autoload :Circle, "eikogram/postsvg/svg/elements/circle"
        autoload :Ellipse, "eikogram/postsvg/svg/elements/ellipse"
        autoload :Line, "eikogram/postsvg/svg/elements/line"
        autoload :Polyline, "eikogram/postsvg/svg/elements/polyline"
        autoload :Polygon, "eikogram/postsvg/svg/elements/polygon"
        autoload :Text, "eikogram/postsvg/svg/elements/text"
        autoload :Image, "eikogram/postsvg/svg/elements/image"
        autoload :Defs, "eikogram/postsvg/svg/elements/defs"
        autoload :ClipPath, "eikogram/postsvg/svg/elements/clip_path"

        class << self
          def load_all!
            constants.each { |c| const_get(c) }
          end
        end
      end
    end
  end
end

# Load every element class so each registers, then seal the table: from here
# it is GLOBAL READ-ONLY -- one deep-frozen table for every Ractor -- and a
# later `Element.register` lands in the calling Ractor's own registry.
# Leaving these to `Svg::Parser` meant `Element::REGISTRY` filled at runtime,
# which no worker Ractor can do.
require "eikogram/postsvg/svg/elements/svg"
require "eikogram/postsvg/svg/elements/group"
require "eikogram/postsvg/svg/elements/path"
require "eikogram/postsvg/svg/elements/rect"
require "eikogram/postsvg/svg/elements/circle"
require "eikogram/postsvg/svg/elements/ellipse"
require "eikogram/postsvg/svg/elements/line"
require "eikogram/postsvg/svg/elements/polyline"
require "eikogram/postsvg/svg/elements/polygon"
require "eikogram/postsvg/svg/elements/text"
require "eikogram/postsvg/svg/elements/image"
require "eikogram/postsvg/svg/elements/defs"
require "eikogram/postsvg/svg/elements/clip_path"
Eikogram::Postsvg::Svg::Element.seal_registry
