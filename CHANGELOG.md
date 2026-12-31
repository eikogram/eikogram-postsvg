# Changelog

All notable changes to Eikogram::Postsvg will be documented in this file.

## [0.3.4] — 2026-12-31

### Changed

* Depend on `eikogram-ps` (renamed from `eikogram-postscript`): the
  PostScript model namespace is `Eikogram::Ps` and the require path is
  `eikogram/ps`.

## [0.3.3] — 2026-12-26

### Fixed — 2026-12-26

* The PS→SVG renderer ignores the body DSC markers that `eikogram-postscript`
  keeps in `Model::Program#body` (`%%Page:`, `%%Trailer`, `%%BeginFont:`, …).
  They are comments with no painting semantics and their classes define no
  `accept`, so a program carrying one raised `NoMethodError` instead of
  converting. A skipped marker is not charged against the execution budget,
  and a marker inside the font dictionary copy idiom no longer hides the
  idiom.

### Changed — 2026-12-26

* An out-of-range numeric literal (`1e400 …`) now raises
  `Eikogram::Postsvg::SyntaxError` ("numeric operand out of range") while the
  program is parsed, instead of `Eikogram::Postsvg::RenderError` while it is
  rendered. The change comes from `eikogram-postscript` 0.2.5, which validates
  numeric operands when it builds the AST. Both classes inherit from
  `Eikogram::Postsvg::Error`, so a caller rescuing that base class is
  unaffected; a caller that rescues `RenderError` alone must also rescue
  `SyntaxError` for these sources.
* The pinned coverage inventory follows the wider Level 2/3 vocabulary of
  `eikogram-postscript` 0.2.5. Thirteen newly registered operators are listed
  as unhandled keywords: `colorimage`, `execform`, `ineofill`, `infill`,
  `instroke`, `inueofill`, `inufill`, `inustroke`, `makepattern`, `ueofill`,
  `ufill`, `ustroke` and `ustrokepath`. None of them is rendered yet.

## [0.3.2] — 2026-12-22

### Changed — 2026-12-22

* The gem is renamed from `postsvg` to `eikogram-postsvg`: the module is
  `Eikogram::Postsvg`, and the executable is `eikogram-postsvg`.
* Depend on `eikogram-postscript` instead of the retired `postscript` gem
  and use the `Eikogram::Postscript` namespace.

### Added — 2026-12-14

**Conversion loss ledger, report and strict mode.**

Every conversion records what it could not represent, and a strict mode
fails the conversion instead of degrading the output.

* `Eikogram::Postsvg::Ledger` — the append-only loss record, in execution order. An
  entry carries `direction`, `feature`, `kind`, `location` and `detail`.
  `kind` is `dropped` or `approximated`. The ledger serializes to a hash,
  YAML and JSON, all with an `entries` array and a `summary` that counts
  each kind, and `to_text` prints one line per loss.
* `Eikogram::Postsvg.to_svg_with_ledger`, `to_ps_with_ledger`,
  `to_eps_with_ledger` and the alias `convert_with_ledger` — return the
  output and its ledger.
* `strict: true` on the conversion methods raises `Eikogram::Postsvg::LossError`,
  which carries the ledger that failed the conversion.
* Nine loss sites joined the ten that already recorded: the default page
  size and an operand read as 0 in the PS→SVG direction, `put`,
  `putinterval` and every `showpage` after the first in the same
  direction, and the default page size, `stroke-dasharray` and the corner
  radii of `<rect>` in the SVG→PS direction, together with the attributes
  that direction cannot represent (`clip-path`, `opacity`,
  `fill-opacity`, `stroke-opacity`, `filter`, `mask`).
* `--report json|text` on every conversion command prints the loss report,
  and `--strict` writes no output and exits with status 3.

### Added — 2026-07-27

**0.2.0 — PS/EPS ⇔ SVG bidirectional pipeline.**

This release rebuilds the converter on a typed domain model and adds
the reverse direction (SVG → PS / EPS).

* `Eikogram::Postsvg::Model::*` — typed PS records (Program, Literals, Operator
  hierarchy). Adding a new PS operator is a new class + one
  `visit_*` method, no switch edit.
* `Eikogram::Postsvg::Source::Lexer` — comment-aware lexer. Replaces the old
  `Tokenizer` whose `gsub(/%[^\n\r]*/)` corruption of string literals
  broke on inputs with literal `%`.
* `Eikogram::Postsvg::Source::AstBuilder` — turns tokens into a `Model::Program`,
  constructing typed operator instances by popping the parse stack in
  reverse source order.
* `Eikogram::Postsvg::Source::OperandStack` — type-aware parse stack with
  permissive pop (returns a `Computed` sentinel on underflow) so
  procedure bodies parse cleanly without runtime context.
* `Eikogram::Postsvg::Model::Operator.consumes` / `.produces` — stack-arity
  declaration. The parser pushes `Computed` sentinels for each value
  an operator produces, keeping parse-time stack shape in sync with
  runtime semantics.
* `Eikogram::Postsvg::Visitors::PsVisitor` — per-category dispatch tables
  (Path, Painting, Color, GraphicsState, Transformations,
  Dictionary, ControlFlow, Device, Arithmetic, Boolean, Stack, Font,
  Container).
* `Eikogram::Postsvg::SvgBuilder` — append-only SVG emitter with clipPath /
  gradient / pattern dedup and a single Y-flip wrapper group.
* `Eikogram::Postsvg::Renderer` — orchestrator for PS → SVG; sets up viewBox,
  opens SVG / closes SVG, enforces `MAX_OUTPUT_BYTES`, handles
  `QuitSignal` cleanly.
* `Eikogram::Postsvg::Svg::*` — typed SVG domain model (Document, Element,
  PathData, Paint, Stroke, TransformList, ClipPathRegistry) +
  Elements (Svg, Group, Path, Rect, Circle, Ellipse, Line, Polyline,
  Polygon, Text, Image, Defs, ClipPath). The `Element` base class
  provides nil-default getters for `fill`, `stroke_paint`, `stroke`,
  `transform`, `children` so handlers never need `respond_to?`.
* `Eikogram::Postsvg::Svg::Parser` — Nokogiri-backed SVG parser.
* `Eikogram::Postsvg::Translation::*` — SVG → PS dispatch (`PsRenderer`,
  `HandlerRegistry`, per-element `Handlers::*`).
* `Eikogram::Postsvg::Translation::ArcConverter` — SVG endpoint-to-center
  arc parametrization (W3C algorithm from SVG 1.1 §F.6.5).
* `Eikogram::Postsvg::Translation::Handlers::PathHandler` — full SVG path
  command coverage (M/L/H/V/C/S/Q/T/A/Z, absolute + relative).
* `Eikogram::Postsvg::Translation::Handlers::PolygonHandler` — closes the
  path before paint (unlike PolylineHandler).
* `Eikogram::Postsvg::Model::Operators::Painting::FillAndStroke` — marker
  operator for elements with both fill and stroke; serializer emits
  `gsave fill grestore stroke`.
* `Eikogram::Postsvg::Model::Operators::Font::*` — findfont, scalefont, setfont,
  show, xyshow, stringwidth, charpath.
* `Eikogram::Postsvg::Model::Operators::Container::*` — type-dispatching
  length / get / put / getinterval / putinterval / forall / astore /
  search / anchorsearch / token / string / cvs that work on strings,
  arrays, and dictionaries.
* `Eikogram::Postsvg::Serializer` — `Model::Program` → PS / EPS source text.
* `Eikogram::Postsvg::Options` — frozen struct for both directions (`eps`,
  `width`, `height`, `viewbox_override`, `verbose`, `page_size`).
* New CLI commands: `postsvg to-svg`, `postsvg to-ps`, `postsvg
  to-eps`. `convert`, `batch`, `version` retained as BC / helpful
  shortcuts.
* New typed error hierarchy: `LexError`, `SyntaxError`, `StackUnderflowError`,
  `UndefinedOperatorError`, `RecursionLimitError`, `SizeLimitError`,
  `UnsupportedElementError`, `UnresolvedReferenceError`,
  `SerializeError`.

### Changed

- Architecture is fully rewritten around the Renderer / Visitor /
  SvgBuilder pattern (modeled on `emfsvg`). The 0.1.0
  Converter / Parser / Parslet pipeline is preserved at
  `lib/eikogram/postsvg/{converter,parser,parser/postscript_parser,
  parser/transform,tokenizer,interpreter,svg_generator,
  graphics_state,colors}.rb` as a reference, but is no longer on
  the autoload path. Its method names are no longer public API.
- `Eikogram::Postsvg::Matrix` and `Eikogram::Postsvg::Color` are now promoted from
  utility module to first-class value types. `Colors` (free functions)
  is removed from the live path; existing callers can `require
  "eikogram/postsvg/colors"` explicitly for the legacy module.
- Specs follow the project's rules: no doubles, no `instance_variable_set`,
  no `send` to private methods, no `respond_to?` for type checks, autoload throughout.

### Fixed

- `PolygonHandler` now emits `closepath` before paint.
- `PathHandler` supports all SVG path commands (M/L/H/V/C/S/Q/T/A/Z,
  absolute and relative).
- All `respond_to?` calls in handlers eliminated (zero remain in
  `lib/`).
- Handler registration is now lazy (auto-triggered on first use)
  instead of eager at file load.
- 6/6 integration fixtures (colors.ps, example_full.ps, file.ps,
  prog.ps, img.ps, img.eps) now convert without error.
- `Eikogram::Postsvg::Error` is loadable again, and `rescue Eikogram::Postsvg::Error`
  catches a failed conversion in either direction. `lib/eikogram/postsvg/errors.rb`
  still redeclared the pre-0.2 PS-side classes that `lib/eikogram/postsvg.rb`
  now aliases from the `postscript` gem, so the first reference to
  `Eikogram::Postsvg::Error` raised `TypeError: superclass mismatch for class
  ParseError` — which also turned every CLI conversion error into a raw
  backtrace instead of `Conversion error: ...`. The hierarchy now has a
  single definition site: `Eikogram::Postsvg::Error` aliases `Postscript::Error`
  (the base class of the errors the `postscript` gem raises), and the
  SVG-side classes inherit from it. `Eikogram::Postsvg::SizeLimitError` is
  exported again instead of raising `NameError`.

### Test coverage

- 99 examples, 0 failures.

