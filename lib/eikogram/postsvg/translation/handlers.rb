# frozen_string_literal: true

module Eikogram
  module Postsvg
    module Translation
      # SVG element handler catalogue. One handler class per supported
      # SVG element. Each implements +.call(element, context)+.
      module Handlers
        autoload :SvgHandler, "eikogram/postsvg/translation/handlers/svg_handler"
        autoload :GroupHandler, "eikogram/postsvg/translation/handlers/group_handler"
        autoload :PathHandler, "eikogram/postsvg/translation/handlers/path_handler"
        autoload :RectHandler, "eikogram/postsvg/translation/handlers/rect_handler"
        autoload :CircleHandler, "eikogram/postsvg/translation/handlers/circle_handler"
        autoload :EllipseHandler, "eikogram/postsvg/translation/handlers/ellipse_handler"
        autoload :LineHandler, "eikogram/postsvg/translation/handlers/line_handler"
        autoload :PolylineHandler, "eikogram/postsvg/translation/handlers/polyline_handler"
        autoload :PolygonHandler, "eikogram/postsvg/translation/handlers/polygon_handler"
        autoload :TextHandler, "eikogram/postsvg/translation/handlers/text_handler"
        autoload :ImageHandler, "eikogram/postsvg/translation/handlers/image_handler"
        autoload :DefsHandler, "eikogram/postsvg/translation/handlers/defs_handler"
        autoload :ClipPathHandler,
                 "eikogram/postsvg/translation/handlers/clip_path_handler"
        autoload :OpenHandler, "eikogram/postsvg/translation/handlers/open_handler"
        autoload :Shared, "eikogram/postsvg/translation/handlers/shared"
      end
    end
  end
end
