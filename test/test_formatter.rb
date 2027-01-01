require 'minitest/autorun'
require 'minitest/mock'

require 'json'
require 'json_tagged_logger'
require 'logger'
require 'stringio'

class FormatterTest < Minitest::Test
  def setup
    @output = StringIO.new
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output))
  end

  %i(fatal error warn info debug).each do |level|
    define_method("test_#{level.to_s}_level") do
      @logger.send(level)

      result = JSON.parse(@output.string)
      assert_equal level.to_s.upcase, result["level"]
    end
  end

  def test_plain_text_message_is_put_in_msg
    message = "hello world"
    @logger.info(message)

    result = JSON.parse(@output.string)
    assert_equal message, result["msg"]
  end

  def test_json_message_is_merged_with_log_document
    message_hash = { key1: "val1", key2: "val2" }

    @logger.info(message_hash.to_json)

    expected_json = { level: "INFO", "time": Time.now }.merge(message_hash).to_json + "\n"

    assert_equal expected_json, @output.string
  end

  def test_plain_tags_are_collected_under_tags_key
    @logger.tagged("tag1", "tag2").info

    results = JSON.parse(@output.string)

    assert_equal ["tag1", "tag2"], results["tags"]
  end

  def test_json_tags_are_merged_with_log_document
    tag1 = { key1: "val1" }.to_json
    tag2 = { key2: "val2" }.to_json

    @logger.tagged(tag1, tag2).info

    results = JSON.parse(@output.string)

    assert_equal "val1", results["key1"]
    assert_equal "val2", results["key2"]
  end

  def test_mixed_json_and_plain_tags_end_up_in_the_right_places
    tag1 = { key1: "val1" }.to_json
    tag2 = "tag2"
    tag3 = { key2: "val2" }.to_json
    tag4 = "tag4"

    @logger.tagged(tag1, tag2, tag3, tag4).info

    results = JSON.parse(@output.string)

    assert_equal [tag2, tag4], results["tags"]
    assert_equal "val1", results["key1"]
    assert_equal "val2", results["key2"]
  end

  def test_malformed_json_treated_as_plain_tag
    tag_missing_quotes_around_key = "{key1:\"val1\"}"

    @logger.tagged(tag_missing_quotes_around_key).info

    results = JSON.parse(@output.string)

    assert_equal [tag_missing_quotes_around_key], results["tags"]
  end

  def test_plain_message_with_all_tag_types
    tag1 = { key1: "val1" }.to_json
    tag2 = "tag2"
    tag3 = { key2: "val2" }.to_json
    tag4 = "tag4"
    tag_missing_quotes_around_key = "{key1:\"val1\"}"
    message = "hello world"

    @logger.tagged(tag1,
                   tag2,
                   tag3,
                   tag4,
                   tag_missing_quotes_around_key).
                   info(message)

    results = JSON.parse(@output.string)

    assert_equal message, results["msg"]
    assert_equal [tag2, tag4, tag_missing_quotes_around_key], results["tags"]
    assert_equal "val1", results["key1"]
    assert_equal "val2", results["key2"]
  end

  def test_json_message_with_all_tag_types
    tag1 = { key1: "val1" }.to_json
    tag2 = "tag2"
    tag3 = { key2: "val2" }.to_json
    tag4 = "tag4"
    tag_missing_quotes_around_key = "{key1:\"val1\"}"
    message_hash = { key3: "val3", key4: "val4" }

    @logger.tagged(tag1,
                   tag2,
                   tag3,
                   tag4,
                   tag_missing_quotes_around_key).
                   info(message_hash.to_json)

    results = JSON.parse(@output.string)

    assert_equal [tag2, tag4, tag_missing_quotes_around_key], results["tags"]
    assert_equal "val1", results["key1"]
    assert_equal "val2", results["key2"]
    assert_equal "val3", results["key3"]
    assert_equal "val4", results["key4"]
  end

  def test_tags_merged_with_tags_in_json_message
    message_hash = { key1: "val1", tags: ["tag1", "tag2"] }

    @logger.tagged("tag3", "tag4").info(message_hash.to_json)

    results = JSON.parse(@output.string)

    assert_equal "val1", results["key1"]
    assert_equal ["tag1", "tag2", "tag3", "tag4"], results["tags"]
  end

  def test_empty_json_tags
    message_hash = { key1: "val1", tags: ["tag1", "tag2"] }

    @logger.tagged("tag3", "tag4", "{}", "{}").info(message_hash.to_json)

    results = JSON.parse(@output.string)

    assert_equal "val1", results["key1"]
    assert_equal ["tag1", "tag2", "tag3", "tag4"], results["tags"]
  end

  def test_non_json_non_string_message
    @logger.info(42)

    results = JSON.parse(@output.string)

    assert_equal "42", results["msg"]
  end

  def test_non_json_non_string_tag
    non_json_non_string_tag = 42

    @logger.tagged(non_json_non_string_tag).info

    results = JSON.parse(@output.string)

    assert_equal ["42"], results["tags"]
  end

  def test_optional_pretty_printing
    @logger.formatter.pretty_print = true

    @logger.info("hello world")

    expected_output = <<~JSON
    {
      "level": "INFO",
      "time": #{Time.now.to_json},
      "msg": "hello world"
    }
    JSON

    assert_equal expected_output, @output.string
  end

  def test_pretty_printing_set_by_initializer
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output), pretty_print: true)

    @logger.info("hello world")

    expected_output = <<~JSON
    {
      "level": "INFO",
      "time": #{Time.now.to_json},
      "msg": "hello world"
    }
    JSON

    assert_equal expected_output, @output.string
  end

  def test_message_value_wins_when_json_tag_has_the_same_key
    @logger.tagged({ path: "/tag", other: "kept" }.to_json).info({ path: "/message" }.to_json)

    assert_equal 1, @output.string.scan('"path"').size

    results = JSON.parse(@output.string)
    assert_equal "/message", results["path"]
    assert_equal "kept", results["other"]
  end

  def test_null_message_value_does_not_discard_tag_value
    @logger.tagged({ path: "/tag" }.to_json).info({ path: nil }.to_json)

    assert_equal "/tag", JSON.parse(@output.string)["path"]
  end

  def test_json_tag_can_override_level
    @logger.tagged({ level: "custom" }.to_json).info("hello")

    assert_equal 1, @output.string.scan('"level"').size
    assert_equal "custom", JSON.parse(@output.string)["level"]
  end

  def test_null_in_json_tag_does_not_discard_level
    @logger.tagged({ level: nil }.to_json).info("hello")

    assert_equal "INFO", JSON.parse(@output.string)["level"]
  end

  def test_json_tag_with_tags_key_is_combined_with_plain_tags
    @logger.tagged({ tags: ["tag1"] }.to_json, "tag2").info("hello")

    assert_equal 1, @output.string.scan('"tags"').size
    assert_equal ["tag1", "tag2"], JSON.parse(@output.string)["tags"]
  end

  def test_non_array_tags_in_json_message_are_combined_with_plain_tags
    @logger.tagged("tag2").info({ tags: "tag1" }.to_json)

    assert_equal ["tag1", "tag2"], JSON.parse(@output.string)["tags"]
  end

  def test_null_tags_in_json_message_keep_plain_tags
    @logger.tagged("tag1").info({ tags: nil }.to_json)

    assert_equal ["tag1"], JSON.parse(@output.string)["tags"]
  end

  def test_invalid_utf8_in_message_is_replaced
    @logger.info("bad \xff byte")

    assert_equal "bad \uFFFD byte", JSON.parse(@output.string)["msg"]
  end

  def test_binary_message_is_converted_to_utf8
    @logger.info("caf\u00e9 \xff".b)

    assert_equal "caf\u00e9 \uFFFD", JSON.parse(@output.string)["msg"]
  end

  def test_message_in_another_encoding_is_converted_to_utf8
    @logger.info("caf\u00e9".encode("ISO-8859-1"))

    assert_equal "caf\u00e9", JSON.parse(@output.string)["msg"]
  end

  def test_binary_tags_are_converted_to_utf8
    @logger.tagged("bad \xff".b, "{\"key1\":\"bad \xff\"}".b).info("hello")

    results = JSON.parse(@output.string)
    assert_equal ["bad \uFFFD"], results["tags"]
    assert_equal "bad \uFFFD", results["key1"]
  end

  def test_message_text_resembling_a_tag_is_kept
    @logger.tagged("T").info("array[T] stays")

    assert_equal "array[T] stays", JSON.parse(@output.string)["msg"]
  end

  def test_json_message_containing_text_resembling_a_tag_is_kept
    @logger.tagged("1").info('{"key1":[1]}')

    assert_equal [1], JSON.parse(@output.string)["key1"]
  end

  def test_tags_are_not_repeated_in_message_when_wrapped_by_active_support
    logger = ActiveSupport::TaggedLogging.new(@logger)
    logger.tagged("tag1") { logger.info("hello") }

    results = JSON.parse(@output.string)
    assert_equal "hello", results["msg"]
    assert_equal ["tag1"], results["tags"]
  end

  ['1.10', '1e5', 'null', 'true', '"quoted"', '[1,2]'].each do |text|
    define_method("test_non_object_json_#{text}_is_logged_as_written") do
      @logger.tagged(text).info(text)

      results = JSON.parse(@output.string)
      assert_equal text, results["msg"]
      assert_equal [text], results["tags"]
    end
  end

  def test_invalid_utf8_tags_are_replaced_without_a_block
    @logger.tagged("bad \xff").info("hello")

    assert_equal ["bad \uFFFD"], JSON.parse(@output.string)["tags"]
  end

  def test_invalid_utf8_tags_are_replaced_with_a_block
    @logger.tagged("bad \xff") { @logger.info("hello") }
    @logger.info("outside")

    inside, outside = @output.string.lines.map { |l| JSON.parse(l) }
    assert_equal ["bad \uFFFD"], inside["tags"]
    refute outside.has_key?("tags")
  end

  def test_message_in_encoding_without_a_converter
    @logger.info("abc \xff".dup.force_encoding("Emacs-Mule"))

    assert_equal "abc \uFFFD", JSON.parse(@output.string)["msg"]
  end

  def test_json_message_that_cannot_be_regenerated_is_logged_as_text
    message = '{"key2":1e400}'
    @logger.tagged({ key1: "val1" }.to_json, "tag1").info(message)

    results = JSON.parse(@output.string)
    assert_equal message, results["msg"]
    assert_equal "val1", results["key1"]
    assert_equal ["tag1"], results["tags"]
  end

  def test_json_tag_that_cannot_be_regenerated_is_logged_as_text
    tag = '{"key1":1e400}'
    @logger.tagged(tag, { key2: "val2" }.to_json).info({ key3: "val3" }.to_json)

    results = JSON.parse(@output.string)
    assert_equal [tag], results["tags"]
    assert_equal "val2", results["key2"]
    assert_equal "val3", results["key3"]
  end

  def test_unpaired_surrogate_in_json_message
    @logger.info('{"key1":"\udfff"}')

    assert_equal "INFO", JSON.parse(@output.string)["level"]
  end

  def test_deeply_nested_tags_in_json_message
    tags = '{"a":' * 99 + "1" + "}" * 99
    @logger.tagged("tag1").info(%({"tags":#{tags}}))

    assert_equal "tag1", JSON.parse(@output.string, max_nesting: 0)["tags"].last
  end

  # Other JSON libraries can replace JSON.generate, and they don't all format
  # times the same way.
  def test_time_is_formatted_before_generating_json
    time = Time.now
    document = nil
    generate = ->(hash, *_options) { document = hash; "{}" }

    JSON.stub(:generate, generate) do
      @logger.formatter.call("INFO", time, nil, "hello")
    end

    assert_equal time.to_s, document[:time]
  end

  def test_repeated_plain_tags_are_logged_once
    @logger.tagged("tag1", "tag2", "tag1").info("hello")

    assert_equal ["tag1", "tag2"], JSON.parse(@output.string)["tags"]
  end

  def test_non_string_tag_is_not_parsed_as_json
    @logger.tagged(:'{"key1":1}').info("hello")

    results = JSON.parse(@output.string)
    assert_equal ['{"key1":1}'], results["tags"]
    refute results.has_key?("key1")
  end

  def test_invalid_utf8_in_nested_list_of_tags_is_replaced
    @logger.tagged(["tag1", ["bad \xff"]]).info("hello")

    assert_equal ["tag1", "bad \uFFFD"], JSON.parse(@output.string)["tags"]
  end
end
