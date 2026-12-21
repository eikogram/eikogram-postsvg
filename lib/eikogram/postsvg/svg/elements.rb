# frozen_string_literal: true

module Eikogram
  module Postsvg
    module Svg
      # Element subclass catalogue. Each subclass is registered with its
      # SVG tag name. The +load_all!+ class method forces each autoload
      # to fire; this populates the Element.registry so Svg::Parser can
      # dispatch by tag name.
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
