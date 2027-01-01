require 'active_support'
require 'active_support/core_ext/array/wrap'
require 'active_support/core_ext/hash/keys'
require 'json'
require 'json_tagged_logger/utf8'

module JsonTaggedLogger
  class Formatter
    include ActiveSupport::TaggedLogging::Formatter

    attr_accessor :pretty_print

    def initialize(pretty_print: false)
      @pretty_print = pretty_print
    end

    def call(severity, time, _progname, message)
      format_for_output(build_log(severity, time, message))
    rescue JSON::JSONError
      # JSON.parse accepts some values that JSON.generate rejects (e.g., 1e400,
      # which becomes Infinity). Log whatever contains them as text instead.
      format_for_output(build_log(severity, time, message, verify: true))
    end

    # ActiveSupport raises on tags that aren't valid in their encoding, so they
    # have to be converted before it sees them.
    def tagged(*tags)
      super(*convert_tags(tags)) { yield self }
    end

    def push_tags(*tags)
      super(*convert_tags(tags))
    end

    private

    def convert_tags(tags)
      tags.flatten.map { |t| t.is_a?(String) ? Utf8.text(t) : t }
    end

    def build_log(severity, time, message, verify: false)
      json_tags, text_tags = extract_tags(verify: verify)

      # Use strings so the output doesn't depend on how the JSON library in use
      # (e.g., Oj in place of the json gem) formats times.
      log = { level: severity, time: time.to_s }.merge(json_tags)

      if text_tags.any?
        log[:tags] = Array.wrap(log[:tags]) + text_tags
      end

      message_text = Utf8.text(message)
      message_hash = parse_json_object(message_text, verify: verify)

      if message_hash
        if log.has_key?(:tags) && message_hash.has_key?(:tags)
          message_hash[:tags] = Array.wrap(message_hash[:tags]) + Array.wrap(log[:tags])
        end

        log.merge!(message_hash)
      else
        log[:msg] = without_injected_tags(message_text).strip
      end

      log
    end

    # Returns the merged contents of all JSON object tags, and a list of all
    # other tags as text.
    def extract_tags(verify:)
      json_tags = {}
      text_tags = []

      current_tags.each do |t|
        tag_text = Utf8.text(t)
        tag_hash = parse_json_object(tag_text, verify: verify) if t.is_a?(String)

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
    def parse_json_object(text, verify:)
      parsed = JSON.parse(text)
      return unless parsed.is_a?(Hash)

      generate(parsed) if verify
      parsed.symbolize_keys.compact
    rescue JSON::JSONError
      nil
    end

    # When logging an unhandled exception, ActionDispatch::DebugExceptions joins
    # the lines of its report with "\n#{formatter.tags_text}". The tags are
    # already in the log document, so remove them from the message. Only the
    # full list of tags at the start of a continuation line is removed. Anything
    # else that looks like a tag is part of the message and is left alone.
    def without_injected_tags(text)
      return text if current_tags.empty? || !text.include?("\n[")

      injected_tags = current_tags.map { |t| "[#{Utf8.text(t)}] " }.join
      text.gsub("\n#{injected_tags}", "\n")
    end

    def format_for_output(log_hash)
      generate(log_hash.compact) + "\n"
    end

    # Combining tags can nest values deeper than JSON.parse allowed, so don't
    # enforce a limit here.
    def generate(hash)
      if pretty_print
        JSON.pretty_generate(hash, max_nesting: 0)
      else
        JSON.generate(hash, max_nesting: 0)
      end
    end
  end
end
