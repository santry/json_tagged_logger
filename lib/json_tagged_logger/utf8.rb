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

    # Converts strings, including those nested in hashes and arrays. Anything
    # else is returned as is.
    def self.value(object)
      case object
      when String
        text(object)
      when Hash
        object.each_with_object({}) { |(k, v), h| h[value(k)] = value(v) }
      when Array
        object.map { |v| value(v) }
      else
        object
      end
    end

    def self.relabel(text)
      text.dup.force_encoding(Encoding::UTF_8).scrub
    end
    private_class_method :relabel
  end
end
