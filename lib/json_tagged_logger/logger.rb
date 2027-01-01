require 'active_support'
require 'json_tagged_logger/local_tag_storage'

module JsonTaggedLogger
  module Logger
    def self.new(logger, pretty_print: false)
      logger = logger.clone
      logger.formatter =  JsonTaggedLogger::Formatter.new(pretty_print: pretty_print)
      logger.extend(self)
    end

    delegate :push_tags, :pop_tags, :clear_tags!, to: :formatter

    def tagged(*tags)
      if block_given?
        formatter.tagged(*tags) { yield self }
      else
        pretty_print = formatter.is_a?(JsonTaggedLogger::Formatter) && formatter.pretty_print
        logger = JsonTaggedLogger::Logger.new(self, pretty_print: pretty_print)
        logger.formatter.extend(LocalTagStorage)
        logger.push_tags(*formatter.current_tags, *tags)
        logger
      end
    end

  end
end
