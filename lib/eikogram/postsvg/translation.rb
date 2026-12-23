# frozen_string_literal: true

module Eikogram
  module Postsvg
    # SVG → PS translation layer. Consumes Svg::* value objects and
    # produces a Model::Program whose records a Serializer can write to
    # PS source. The model is the single source of truth: handlers
    # build records; the serializer consumes them later.
    module Translation
      autoload :PsRenderer, "eikogram/postsvg/translation/ps_renderer"
      autoload :HandlerRegistry, "eikogram/postsvg/translation/handler_registry"
      autoload :Context, "eikogram/postsvg/translation/context"
      autoload :RecordEmitter, "eikogram/postsvg/translation/record_emitter"
      autoload :Handlers, "eikogram/postsvg/translation/handlers"
      autoload :BoundingBox, "eikogram/postsvg/translation/bounding_box"
      autoload :ArcConverter, "eikogram/postsvg/translation/arc_converter"
    end
  end
end
