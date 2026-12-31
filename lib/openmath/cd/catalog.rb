# frozen_string_literal: true

require "digest"
require "yaml"

module Openmath
  module CD
    # The pinned official content dictionaries bundled with the gem
    # (data/cds, provenance in data/cds/PROVENANCE.md, checksums in
    # data/cds/manifest.yml). The collection loads as data and answers
    # symbol resolution; the drift report checks a symbol map against the
    # official symbol definitions; the official STS signatures load alongside
    # so applications can be checked against their declared types.
    module Catalog
      SCHEMA = "openmath-cds-manifest/1"
      DATA_DIR = File.expand_path("../../../data/cds", __dir__).freeze
      MANIFEST_PATH = File.join(DATA_DIR, "manifest.yml").freeze

      module_function

      def load_manifest
        document = YAML.safe_load_file(MANIFEST_PATH, aliases: false)
        unless document["schema"] == SCHEMA
          raise "openmath: #{MANIFEST_PATH}: schema is not #{SCHEMA}"
        end

        Context.share(document)
      end

      MANIFEST = load_manifest

      def manifest
        MANIFEST
      end

      # The CD documents of data/cds as a loaded Collection, cached for the
      # calling Ractor's Context.
      def collection
        Context.current.fetch(:openmath_cd_catalog_collection) do
          result = Collection.new
          manifest.fetch("cds").each do |entry|
            result.load(File.join(DATA_DIR, entry.fetch("file")))
          end
          result
        end
      end

      # The official STS signature documents of data/cds/sts as a loaded
      # SignatureCollection, cached for the calling Ractor's Context.
      def signatures
        Context.current.fetch(:openmath_cd_catalog_signatures) do
          result = SignatureCollection.new
          manifest.fetch("signatures", []).each do |entry|
            result.load(File.join(DATA_DIR, entry.fetch("file")))
          end
          result
        end
      end

      # The stock symbols of a CD (the CDName's definitions), or nil when
      # the CD is not bundled.
      def symbols(cd)
        document = collection[cd]
        document&.symbol_names
      end

      def bundled?(cd)
        !collection[cd].nil?
      end

      # Whether the bundled official CDs define +cd+/+name+.
      def include?(cd:, name:)
        !collection.resolve(cd: cd, name: name).nil?
      end

      # The drift report for a symbol map: every entry the official
      # collection does not define, with its reason. +entries+ are
      # "cd/name" strings or [cd, name] pairs; the local pmquant CD is not
      # part of the official collection and is reported only when asked
      # (include_local: true).
      def drift(entries, include_local: false)
        entries.filter_map do |entry|
          cd, name = entry.is_a?(String) ? entry.split("/", 2) : entry
          next if !include_local && cd == "pmquant"

          document = collection[cd]
          if document.nil?
            { "entry" => "#{cd}/#{name}", "cd" => cd, "name" => name,
              "reason" => "unknown CD" }
          elsif document.definition_for(name).nil?
            { "entry" => "#{cd}/#{name}", "cd" => cd, "name" => name,
              "reason" => "undefined symbol" }
          end
        end
      end

      # Verifies every pinned file's sha256 against the manifest; returns
      # the list of mismatches (empty when the bundle is intact).
      def manifest_mismatches
        files = manifest.fetch("cds").map { |entry| entry.fetch("file") } +
          manifest.fetch("signatures", []).map { |entry| entry.fetch("file") }
        files.flat_map do |file|
          path = File.join(DATA_DIR, file)
          expected = (manifest.fetch("cds") + manifest.fetch("signatures", []))
            .find { |entry| entry["file"] == file }.fetch("sha256")
          next [{ "file" => file, "reason" => "missing" }] unless File.file?(path)

          actual = Digest::SHA256.file(path).hexdigest
          actual == expected ? [] : [{ "file" => file, "expected" => expected,
                                      "actual" => actual }]
        end
      end

      # The symbol list of every bundled CD, for coverage counts.
      def symbol_counts
        manifest.fetch("cds").to_h do |entry|
          [entry.fetch("cd"), Array(symbols(entry.fetch("cd"))).size]
        end
      end
    end
  end
end
