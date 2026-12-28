# frozen_string_literal: true

module Eikogram
  module Postsvg
    module Visitors
      class PsVisitor
        # Painting operator handlers. Each flushes the current path
        # through the SvgBuilder with the appropriate mode and color,
        # then resets the path.
        module Painting
          # Each use of a deduplicated clip can have its own transform.
          TransformedClip = Struct.new(:id, :ctm) do
            alias_method :to_s, :id
          end
          private_constant :TransformedClip

          def visit_stroke(_op, _ctx)
            flush_path(:stroke)
            clear_current_path
          end

          def visit_fill(_op, _ctx)
            flush_path(:fill)
            clear_current_path
          end

          def visit_eofill(_op, _ctx)
            flush_path(:fill)
            clear_current_path
          end

          def visit_clip(_op, _ctx)
            apply_clip(:nonzero)
          end

          def visit_eoclip(_op, _ctx)
            apply_clip(:evenodd)
          end

          # eikogram-postscript models the Level 2 rect painting operators as
          # typed operators. postsvg does not render them yet, so route them
          # through the unhandled-operator path (ledger entry and SVG
          # comment), as the previous UnknownOperator nodes did.
          def visit_rectfill(op, ctx)
            visit_unknown(op, ctx)
          end

          def visit_rectstroke(op, ctx)
            visit_unknown(op, ctx)
          end

          private

          def apply_clip(rule)
            # Both rules yield an empty intersection for an empty path.
            if @path.empty?
              return @graphics.update(clip_paths: [@builder.register_clip_path("")])
            end

            ctx = @graphics.current
            # Each saved state can retain the entire array copied by the next clip.
            consume_step!(ctx.clip_paths.length) if @recursion_depth.positive?
            clip = @builder.register_clip_path(@path.to_path_d(ctx.ctm), rule: rule)
            clip = TransformedClip.new(clip, ctx.ctm).freeze unless ctx.ctm.identity?
            # Clipping preserves the current point, which may have moved since moveto.
            @graphics.update(clip_paths: ctx.clip_paths + [clip],
                             last_text_position: path_position)
            @path.reset
          end

          def clip_matrix(clip)
            clip.is_a?(TransformedClip) ? clip.ctm : GraphicsContext::DEFAULTS.fetch(:ctm)
          end

          # Emit the current path as a <path> element. Takes the current
          # CTM into account: when the CTM is not identity, wraps in a
          # <g transform="..."> and pre-decomposes the transform.
          def flush_path(mode)
            return if @path.empty?

            d = @path.to_path_d(@graphics.current.ctm)
            ctx = @graphics.current
            transform_str = build_transform_string(ctx)
            clip_id = ctx.clip_paths.last

            if transform_str
              @builder.open_group(transform: transform_str, clip_path_id: clip_id)
              emit_path(d, mode, ctx)
              @builder.close_group
            else
              emit_path(d, mode, ctx, clip_path_id: clip_id)
            end
          end

          def emit_path(d, mode, ctx, clip_path_id: nil)
            @builder.path(
              d: d, mode: mode,
              color: ctx.fill_color,
              stroke_color: ctx.stroke_color,
              stroke_width: ctx.stroke_width,
              line_cap: ctx.line_cap,
              line_join: ctx.line_join,
              dash: ctx.dash,
              clip_path_id: clip_path_id
            )
          end

          def build_transform_string(ctx)
            return nil if ctx.ctm.identity?

            decomp = ctx.ctm.decompose
            tx = decomp[:translate]
            sc = decomp[:scale]
            unless [tx[:x], tx[:y], decomp[:rotate], sc[:x], sc[:y]].all?(&:finite?)
              raise RenderError, "non-finite transformation"
            end

            parts = []
            parts << "translate(#{FormatNumber.call(tx[:x])} #{FormatNumber.call(tx[:y])})" if tx[:x].abs > 1e-6 || tx[:y].abs > 1e-6
            parts << "rotate(#{FormatNumber.call(decomp[:rotate])})" if decomp[:rotate].abs > 1e-6
            if (sc[:x] - 1).abs > 1e-6 || (sc[:y] - 1).abs > 1e-6
              parts << "scale(#{FormatNumber.call(sc[:x])} #{FormatNumber.call(sc[:y])})"
            end
            parts.empty? ? nil : parts.join(" ")
          end
        end
      end
    end
  end
end
