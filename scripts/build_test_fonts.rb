# frozen_string_literal: true

# Run with bundle exec ruby scripts/build_test_fonts.rb. These original
# metrics fixtures have blank glyphs and zero creation/modification dates.
require "fontisan"

module TestFonts
  CODES = " Helo".bytes.freeze
  DIRECTORY = File.expand_path("../spec/fixtures/fonts", __dir__)

  module_function

  def cmap
    # Format 4, one segment per character and a final sentinel.
    codes = CODES + [0xffff]
    deltas = CODES.each_with_index.map { |code, i| i + 1 - code } + [1]
    [0, 1, 3, 1, 12, 4, 64, 0, 12, 8, 2, 4, *codes, 0, *codes,
     *deltas, *Array.new(6, 0)].pack("n4Nn*")
  end

  def names(family)
    names = { 1 => family, 2 => "Regular", 4 => family, 6 => family }
    strings = +"".b
    records = names.map do |id, name|
      data = name.encode("UTF-16BE").b
      record = [3, 1, 0x409, id, data.bytesize, strings.bytesize].pack("n*")
      strings << data
      record
    end
    [0, names.size, 6 + (12 * names.size)].pack("n*") + records.join + strings
  end

  def index(items)
    offsets = [1]
    items.each { |item| offsets << (offsets.last + item.bytesize) }
    [items.size, 1, *offsets].pack("nC*") + items.join
  end

  def cff(family, widths)
    header = [1, 0, 4, 1].pack("C*") + index([family])
    # Fixed-size DICT offsets, then empty String and Global Subr indexes.
    charset = [0, *CODES.map { |code| code - 31 }].pack("Cn*")
    nominal = 496
    strings = index(widths.map.with_index do |width, id|
      # H declares a vertical stem directly before hintmask. Its width
      # delta precedes the stem operands, not the subsequent hmoveto.
      hints = id == 2 ? [139, 189, 19, 128] : []
      [28, width - nominal, *hints, 139, 22, 14].pack("CnC*")
    end)
    private_dict = [28, 500, 20, 28, nominal, 21].pack("CnCCnC")
    charset_offset = header.bytesize + 5 + 19 + 4
    strings_offset = charset_offset + charset.bytesize
    top = [29, charset_offset, 15, 29, strings_offset, 17,
           139 + private_dict.bytesize, 29, strings_offset + strings.bytesize, 18].pack("CNCCNCCCNC")
    header + index([top]) + [0, 0].pack("nn") + charset + strings + private_dict
  end

  def tables(family, widths)
    {
      "head" => [0x10000, 0x10000, 0, 0x5f0f3cf5, 3, 1000, 0, 0,
                 0, 0, 0, 0, 0, 8, 2, 0, 0].pack("N4n2Q>2n9"),
      "hhea" => [0x10000, 800, -200, 0, widths.max, 0, 0, 0, 1,
                 0, 0, 0, 0, 0, 0, 0, widths.size].pack("Nn*"),
      "hmtx" => widths.flat_map { |width| [width, 0] }.pack("n*"),
      "cmap" => cmap,
      "name" => names(family),
      "post" => [0x30000].pack("N").ljust(32, "\0"),
      "OS/2" => [0, 500, 400, 5, "TEST", 64, CODES.first, CODES.last,
                 800, -200, 0, 800, 200].pack("n4x50a4n8"),
    }
  end

  def write(filename, flavor, tables)
    sorted = tables.sort.to_h
    bytes = Fontisan::SfntBuilder.build(flavor: flavor, tables: sorted)
    head = 12 + (16 * sorted.keys.index("head"))
    offset = bytes.unpack1("@#{head + 8}N")
    bytes[offset + 8, 4] = [0xb1b0afba - bytes.unpack("N*").sum].pack("N")
    File.binwrite(File.join(DIRECTORY, filename), bytes)
  end

  def build
    widths = [500, 250, 700, 500, 250, 550]
    ttf = tables("PostsvgMetricsTT", widths)
    ttf["maxp"] = [0x10000, widths.size, 0, 0, 0, 0, 1].pack("Nn*").ljust(32, "\0")
    ttf["loca"] = "\0" * (2 * (widths.size + 1))
    ttf["glyf"] = "\0" * 4
    write("postsvg-metrics.ttf", 0x10000, ttf)

    widths = [500, 250, 750, 500, 300, 550]
    otf = tables("PostsvgMetricsCFF", widths)
    otf["maxp"] = [0x5000, widths.size].pack("Nn")
    otf["CFF "] = cff("PostsvgMetricsCFF", widths)
    write("postsvg-metrics.otf", 0x4f54544f, otf)
  end
end

TestFonts.build
