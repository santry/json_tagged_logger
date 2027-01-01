module JsonTaggedLogger
  # JSON must be UTF-8, and logging shouldn't raise because of a stray byte in,
  # say, a request header. Invalid bytes are replaced with U+FFFD.
  module Utf8
    def self.text(object)
      text = object.to_s

      case text.encoding
      when Encoding::UTF_8
        text.scrub
      when Encoding::BINARY
        relabel(text)
      else
        begin
          text.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
        rescue EncodingError # Ruby has no converter for some encodings
          relabel(text)
        end
      end
    end

    # Like object.to_json, but invalid bytes in any nested string are replaced.
    def self.to_json(object)
      # as_json reduces other objects (e.g., a Set) to hashes, arrays and
      # strings. It's always available in a Rails app.
      object = object.as_json if object.respond_to?(:as_json)

      convert(object).to_json
    end

    def self.convert(object)
      case object
      when String
        text(object)
      when Hash
        object.each_with_object({}) { |(k, v), h| h[convert(k)] = convert(v) }
      when Array
        object.map { |v| convert(v) }
      else
        object
      end
    end
    private_class_method :convert

    def self.relabel(text)
      text.dup.force_encoding(Encoding::UTF_8).scrub
    end
    private_class_method :relabel
  end
end
