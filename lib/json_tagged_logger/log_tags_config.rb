require 'action_dispatch'
require 'json_tagged_logger/utf8'

module JsonTaggedLogger
  class LogTagsConfig
    def self.generate(*tags)
      tags.map do |tag|
        if tag.is_a?(String)
          tag
        elsif tag.is_a?(Proc) && tag.arity == 1
          tag
        elsif tag.is_a?(Symbol) && ActionDispatch::Request.method_defined?(tag)
          -> (request) { Utf8.to_json({ tag => request.send(tag) }) }
        else
          raise ArgumentError, "Only strings, symbols that ActionDispatch::Request responds to or single-argument Procs allowed. You provided '#{tag.inspect}'."
        end
      end
    end
  end
end
