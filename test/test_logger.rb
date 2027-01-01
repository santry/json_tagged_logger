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

  def test_tagged_without_block_does_not_leave_tags_in_thread_storage
    @logger.tagged("tag1") { @logger.info("hello") }
    assert tags_in_thread_storage?(@logger.formatter), "expected to find tags where ActiveSupport keeps them"

    tagged_logger = @logger.tagged("tag1").tagged("tag2")
    tagged_logger.info("hello")

    refute tags_in_thread_storage?(tagged_logger.formatter)
  end

  def test_tagged_without_block_includes_tags_from_enclosing_block
    @logger.tagged("tag1") { @logger.tagged("tag2").info("inside") }
    @logger.info("outside")

    inside, outside = @output.string.lines.map { |l| JSON.parse(l) }
    assert_equal ["tag1", "tag2"], inside["tags"]
    refute outside.has_key?("tags")
  end

  def test_tagged_without_block_keeps_tags_in_other_threads
    tagged_logger = @logger.tagged("tag1")

    Thread.new { tagged_logger.info("hello") }.join

    assert_equal ["tag1"], JSON.parse(@output.string)["tags"]
  end

  private

  def tags_in_thread_storage?(formatter)
    key = "activesupport_tagged_logging_tags:#{formatter.object_id}"

    if defined?(ActiveSupport::IsolatedExecutionState)
      storage = ActiveSupport::IsolatedExecutionState
      storage.key?(key) || storage.key?(key.to_sym)
    else
      Thread.current.key?(key)
    end
  end
end
