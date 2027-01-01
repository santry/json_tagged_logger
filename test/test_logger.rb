require 'minitest/autorun'

require 'json_tagged_logger'
require 'logger'
require 'pp' # adds an unrelated pretty_print method to every object
require 'stringio'

class LoggerTest < Minitest::Test
  def setup
    @output = StringIO.new
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output))
  end

  def test_new_adds_formatter_to_logger
    assert @logger.formatter.is_a?(JsonTaggedLogger::Formatter)
  end

  def test_new_creates_tagged_logging_logger
    assert @logger.respond_to?(:tagged)
  end

  def test_new_accepts_pretty_print_option_for_formatter
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output), pretty_print: true)
    assert @logger.formatter.pretty_print
  end

  def test_tagged_without_block_keeps_pretty_print
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output), pretty_print: true)
    tagged_logger = @logger.tagged("tag1").tagged("tag2")

    tagged_logger.info("hello")

    assert_includes @output.string, "{\n  \"level\": \"INFO\",\n"
    assert_equal ["tag1", "tag2"], JSON.parse(@output.string)["tags"]
  end

  def test_tagged_without_block_when_formatter_has_no_pretty_print_option
    formatter = ActiveSupport::Logger::SimpleFormatter.new
    formatter.extend(ActiveSupport::TaggedLogging::Formatter)
    @logger.formatter = formatter

    @logger.tagged("tag1").info("hello")

    assert_equal ["tag1"], JSON.parse(@output.string)["tags"]
  end
end
