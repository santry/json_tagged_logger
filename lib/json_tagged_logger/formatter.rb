require 'active_support'
require 'active_support/core_ext/array/wrap'
require 'active_support/core_ext/hash/keys'
require 'json'

module JsonTaggedLogger
  class Formatter
    include ActiveSupport::TaggedLogging::Formatter

    attr_accessor :pretty_print

    def initialize(pretty_print: false)
      @pretty_print = pretty_print
    end

    def call(severity, time, _progname, message)
      json_tags, text_tags = extract_tags

      log = { level: severity, time: time }.merge(json_tags)

      if text_tags.any?
        log[:tags] = Array.wrap(log[:tags]) + text_tags
      end

      message_text = to_utf8(message)
      message_hash = parse_json_object(message_text)

      if message_hash
        if log.has_key?(:tags) && message_hash.has_key?(:tags)
          message_hash[:tags] = Array.wrap(message_hash[:tags]) + Array.wrap(log[:tags])
        end

        log.merge!(message_hash)
      else
        log[:msg] = message_text.strip
      end

      format_for_output(log)
    end

    private

    # Returns the merged contents of all JSON object tags, and a list of all
    # other tags as text.
    def extract_tags
      json_tags = {}
      text_tags = []

      current_tags.each do |t|
        tag_text = to_utf8(t)
        tag_hash = parse_json_object(tag_text) if t.is_a?(String)

        if tag_hash
          json_tags.merge!(tag_hash)
        else
          text_tags << tag_text
        end
      end

      [json_tags, text_tags.uniq]
    end

    # Returns nil for anything other than a JSON object, so that text that
    # happens to be valid JSON (e.g., "1.10") is logged as it was written.
    #
    # Keys are symbolized so that they replace, rather than duplicate, existing
    # keys in the log document. Nulls are dropped so they don't replace
    # existing values.
    def parse_json_object(text)
      parsed = JSON.parse(text)
      parsed.symbolize_keys.compact if parsed.is_a?(Hash)
    rescue JSON::ParserError
      nil
    end

    # JSON must be UTF-8, and a logger shouldn't raise because of a stray byte.
    def to_utf8(object)
      text = object.to_s

      if text.encoding == Encoding::BINARY
        text.dup.force_encoding(Encoding::UTF_8).scrub
      elsif text.encoding == Encoding::UTF_8
        text.scrub
      else
        text.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
      end
    end

    def format_for_output(log_hash)
      compacted_log = log_hash.compact

      output_json = if pretty_print
                      JSON.pretty_generate(compacted_log)
                    else
                      JSON.generate(compacted_log)
                    end

      output_json + "\n"
    end
  end
end
