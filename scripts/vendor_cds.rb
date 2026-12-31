#!/usr/bin/env ruby
# frozen_string_literal: true

# Vendors the pinned official OpenMath CDs and STS signature files
# (data/cds) from an OpenMath/CDs checkout, writing manifest.yml with the
# sha256 of every file. With --check, verifies the bundled files against
# the manifest instead.
#
#   ruby scripts/vendor_cds.rb [--check] [path/to/cds/checkout]
#
# The default checkout is the workspace's openmath-reference/cds.
require "digest"
require "yaml"

ROOT = File.expand_path("..", __dir__)
DATA_DIR = File.join(ROOT, "data", "cds")
MANIFEST_PATH = File.join(DATA_DIR, "manifest.yml")
CHECKOUT = File.expand_path("../../openmath-reference/cds", __dir__)

SCHEMA = "openmath-cds-manifest/1"
COMMIT = "cbf6075"

# The official CDs the MathML 4 operator table, the binding table, the CD
# model and the bundled STS signatures reference.
OFFICIAL_CDS = %w[
  arith1 calculus1 complex1 error fns1 integer1 interval1 linalg1 linalg2
  limit1 list1 logic1 mathmltypes minmax1 multiset1 nums1 piece1 quant1
  relation1 rounding1 s_data1 s_dist1 set1 setname1 sts transc1 veccalc1
].freeze
EXPERIMENTAL_CDS = %w[mathmlkeys linalg3].freeze

def sha256(path)
  Digest::SHA256.file(path).hexdigest
end

def check
  manifest = YAML.safe_load_file(MANIFEST_PATH, aliases: false)
  raise "schema is not #{SCHEMA}" unless manifest["schema"] == SCHEMA

  entries = manifest.fetch("cds") + manifest.fetch("signatures", [])
  problems = entries.filter_map do |entry|
    path = File.join(DATA_DIR, entry.fetch("file"))
    next "#{entry['file']}: missing" unless File.file?(path)

    actual = sha256(path)
    next if actual == entry.fetch("sha256")

    "#{entry['file']}: sha256 #{actual} differs from #{entry['sha256']}"
  end
  if problems.empty?
    puts "data/cds verified: #{manifest.fetch('cds').size} CDs, " \
         "#{manifest.fetch('signatures', []).size} signature files"
  else
    warn problems.join("\n")
    exit 1
  end
end

def vendor(checkout)
  cds = OFFICIAL_CDS.map { |cd| [cd, File.join(checkout, "cd", "Official", "#{cd}.ocd"), "official"] } +
    EXPERIMENTAL_CDS.map { |cd| [cd, File.join(checkout, "cd", "experimental", "#{cd}.ocd"), "experimental"] }
  signatures = OFFICIAL_CDS.map { |cd| [cd, File.join(checkout, "sts", "#{cd}.sts")] }

  require "fileutils"
  FileUtils.mkdir_p(File.join(DATA_DIR, "sts"))
  manifest_cds = cds.map do |cd, source, status|
    raise "missing CD: #{source}" unless File.file?(source)

    FileUtils.cp(source, File.join(DATA_DIR, "#{cd}.ocd"))
    { "cd" => cd, "file" => "#{cd}.ocd", "status" => status,
      "sha256" => sha256(source) }
  end
  manifest_signatures = signatures.filter_map do |cd, source|
    next unless File.file?(source)

    FileUtils.cp(source, File.join(DATA_DIR, "sts", "#{cd}.sts"))
    { "cd" => cd, "file" => "sts/#{cd}.sts", "sha256" => sha256(source) }
  end

  lines = [
    "# Pinned official OpenMath content dictionaries and STS signature files.",
    "# Verbatim copies from the OpenMath/CDs collection (github.com/OpenMath/CDs),",
    "# commit #{COMMIT}: .ocd files from cd/Official (the two experimental CDs,",
    "# mathmlkeys and linalg3, from cd/experimental); .sts files from sts/.",
    "# Regenerate with scripts/vendor_cds.rb; verify with vendor_cds.rb --check.",
    "schema: #{SCHEMA}",
    "source: https://github.com/OpenMath/CDs",
    "commit: #{COMMIT}",
    "cds:",
  ]
  manifest_cds.each do |entry|
    lines << "  - { cd: #{entry['cd']}, file: #{entry['file']}, status: #{entry['status']}, sha256: #{entry['sha256']} }"
  end
  lines << "signatures:"
  manifest_signatures.each do |entry|
    lines << "  - { cd: #{entry['cd']}, file: #{entry['file']}, sha256: #{entry['sha256']} }"
  end
  File.write(MANIFEST_PATH, lines.join("\n") + "\n")
  puts "vendored #{manifest_cds.size} CDs, #{manifest_signatures.size} signature files"
end

if ARGV.include?("--check")
  check
else
  path = ARGV.find { |arg| !arg.start_with?("--") } || CHECKOUT
  vendor(File.expand_path(path))
end
