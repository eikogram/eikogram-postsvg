# frozen_string_literal: true

require "bundler/gem_tasks"
require "digest"
require "fileutils"
require "rspec/core/rake_task"
require "rubocop/rake_task"
require "yaml"

RSpec::Core::RakeTask.new(:spec)
RuboCop::RakeTask.new

task default: %i[spec rubocop]

module LedgerCorpus
  ROOT = File.expand_path("spec/fixtures", __dir__)
  REPORT = File.join(ROOT, "ledger/corpus.yml")

  def self.generate
    require "eikogram/postsvg"

    paths = Dir.glob(Eikogram::Postsvg::Coverage::CORPUS_GLOB, base: ROOT)
    YAML.dump(paths.sort.to_h { |path| [path, convert(path)] })
  end

  def self.convert(path)
    source = File.read(File.join(ROOT, path))
    _, ledger = if path.end_with?(".svg")
                  Eikogram::Postsvg.to_ps_with_ledger(source)
                else
                  Eikogram::Postsvg.to_svg_with_ledger(source)
                end
    { "status" => "ok", "ledger" => ledger.to_h }
  rescue Eikogram::Postsvg::Error => e
    { "status" => "error", "class" => e.class.name, "message" => e.message }
  end
  private_class_method :convert
end

namespace :ledger do
  desc "Regenerate the pinned loss report for the conversion corpus"
  task :corpus do
    report = LedgerCorpus.generate
    FileUtils.mkdir_p(File.dirname(LedgerCorpus::REPORT))
    File.binwrite(LedgerCorpus::REPORT, report)
  end
end

module CoverageSurface # rubocop:disable Style/OneClassPerFile
  REPORT = File.expand_path("spec/fixtures/coverage/surface.yml", __dir__)

  def self.generate
    require "eikogram/postsvg"

    Eikogram::Postsvg::Coverage.new.to_yaml
  end
end

namespace :coverage do
  desc "Regenerate the pinned operator and element mapping report"
  task :surface do
    FileUtils.mkdir_p(File.dirname(CoverageSurface::REPORT))
    File.binwrite(CoverageSurface::REPORT, CoverageSurface.generate)
  end

  desc "Regenerate runtime mapping counts for the conversion corpus"
  task :corpus do
    require "eikogram/postsvg"

    path = File.join(LedgerCorpus::ROOT, "coverage/corpus.yml")
    report = Eikogram::Postsvg::Coverage.corpus_report(root: LedgerCorpus::ROOT)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, YAML.dump(report))
  end

  desc "Regenerate the measured PS operator and DSC coverage census"
  task :ps do
    require_relative "spec/support/coverage/ps_operator_census"

    output = File.join(__dir__, "docs/coverage/ps-operators.adoc")
    FileUtils.mkdir_p(File.dirname(output))
    File.binwrite(output, Coverage::PsOperatorCensus.new.report)
  end
end

namespace :round_trip do
  desc "Regenerate pinned PostScript and EPS output for the round-trip corpus"
  task :regenerate_goldens do
    require "eikogram/postsvg"

    root = File.expand_path("spec/fixtures/round_trip", __dir__)
    manifest = YAML.safe_load_file(File.join(root, "manifest.yml"))

    manifest.fetch("fixtures").each do |entry|
      svg_path = File.join(root, entry.fetch("file"))
      svg = File.read(svg_path)
      File.binwrite(svg_path.sub(/\.svg\z/, ".ps.golden"), Eikogram::Postsvg.to_ps(svg))
      File.binwrite(svg_path.sub(/\.svg\z/, ".eps.golden"), Eikogram::Postsvg.to_eps(svg))
    end
  end
end

module CanonicalSvgCorpus # rubocop:disable Style/OneClassPerFile
  ROOT = File.expand_path("spec/fixtures", __dir__)
  OUTPUT = File.join(ROOT, "canonical_svg")

  def self.generate
    require "eikogram/postsvg"

    goldens = {}
    fixtures = Dir.glob("{ps2svg/new_tests/*.ps,round_trip/**/*.ps.golden}", base: ROOT)
      .sort.to_h do |source|
        entry, svg = convert(source)
        goldens[entry.fetch("golden")] = svg if svg
        [source, entry]
      end
    [YAML.dump("fixtures" => fixtures), goldens]
  end

  def self.convert(source)
    svg = Eikogram::Postsvg.to_svg(File.read(File.join(ROOT, source))).b
    golden = source.sub(/\.ps(?:\.golden)?\z/, ".svg.golden")
    [{ "status" => "ok", "golden" => golden,
       "sha256" => Digest::SHA256.hexdigest(svg) }, svg]
  rescue Eikogram::Postsvg::Error => e
    [{ "status" => "error", "class" => e.class.name, "message" => e.message }, nil]
  end
  private_class_method :convert
end

namespace :canonical do
  desc "Regenerate canonical SVG goldens and the forward corpus manifest"
  task :regenerate_svg_goldens do
    manifest, goldens = CanonicalSvgCorpus.generate
    root = CanonicalSvgCorpus::OUTPUT
    goldens.each do |name, svg|
      path = File.join(root, name)
      FileUtils.mkdir_p(File.dirname(path))
      File.binwrite(path, svg)
    end
    (Dir.glob("**/*.svg.golden", base: root) - goldens.keys).each do |name|
      File.delete(File.join(root, name))
    end
    File.binwrite(File.join(root, "manifest.yml"), manifest)
  end
end

# Link checking tasks
namespace :check do
  desc "Check internal documentation links only (recommended for CI)"
  task :links do
    puts "Checking internal documentation links..."
    puts "(External URLs are skipped to avoid anti-bot measures)"
    puts

    # Check if lychee is installed
    unless system("which lychee > /dev/null 2>&1")
      puts "\n❌ Error: lychee is not installed."
      puts "\nInstall lychee using one of these methods:"
      puts "  - cargo install lychee (requires Rust)"
      puts "  - brew install lychee (macOS)"
      puts "  - See https://lychee.cli.rs/ for more options"
      exit 1
    end

    # Run lychee with --offline to check only internal links
    success = system(
      "lychee",
      "--config", "lychee.toml",
      "--offline",
      "--format", "detailed",
      "docs/**/*.adoc",
      "README.adoc"
    )

    if success
      puts "\n✅ All internal documentation links are valid!"
    else
      puts "\n❌ Broken internal links found. See output above for details."
      exit 1
    end
  end

  desc "Check all links including external URLs (may have false positives)"
  task :links_all do
    puts "Checking all documentation links (internal + external)..."
    puts "⚠️  Note: External URLs may fail due to rate limiting or anti-bot measures"
    puts

    unless system("which lychee > /dev/null 2>&1")
      puts "\n❌ Error: lychee is not installed."
      puts "\nInstall lychee using one of these methods:"
      puts "  - cargo install lychee (requires Rust)"
      puts "  - brew install lychee (macOS)"
      puts "  - See https://lychee.cli.rs/ for more options"
      exit 1
    end

    success = system(
      "lychee",
      "--config", "lychee.toml",
      "--format", "detailed",
      "docs/**/*.adoc",
      "README.adoc"
    )

    if success
      puts "\n✅ All links are valid!"
    else
      puts "\n❌ Some links failed validation."
      puts "Note: External URL failures may be due to anti-bot measures, not actual broken links."
      exit 1
    end
  end

  desc "Check documentation links (verbose output)"
  task :links_verbose do
    puts "Checking internal documentation links (verbose)..."

    unless system("which lychee > /dev/null 2>&1")
      puts "\n❌ Error: lychee is not installed."
      puts "\nInstall lychee using one of these methods:"
      puts "  - cargo install lychee (requires Rust)"
      puts "  - brew install lychee (macOS)"
      puts "  - See https://lychee.cli.rs/ for more options"
      exit 1
    end

    success = system(
      "lychee",
      "--config", "lychee.toml",
      "--offline",
      "--format", "detailed",
      "--verbose",
      "docs/**/*.adoc",
      "README.adoc"
    )

    if success
      puts "\n✅ All internal links are valid!"
    else
      puts "\n❌ Broken links found. See output above for details."
      exit 1
    end
  end
end
