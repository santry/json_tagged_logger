require 'minitest/autorun'

require 'action_dispatch'
require 'action_view'
require 'json_tagged_logger'
require 'logger'
require 'rack/mock'
require 'stringio'

# Rails adds tags to the text of its exception reports itself, so this runs the
# middleware that does it.
class RailsExceptionLoggingTest < Minitest::Test
  def setup
    @output = StringIO.new
    @logger = JsonTaggedLogger::Logger.new(::Logger.new(@output))
  end

  def test_tags_are_not_repeated_in_exception_report
    json_tag = { request_id: "1234" }.to_json

    @logger.tagged(json_tag, "tag1") { log_exception("array[tag1] kaboom") }

    logs = @output.string.lines.map { |l| JSON.parse(l) }
    report = logs.map { |l| l["msg"] }.join("\n")

    assert_includes report, "RuntimeError (array[tag1] kaboom):"
    assert_operator report.scan(__FILE__).size, :>=, 2
    refute_includes report, "[tag1] /"
    refute_includes report, "[#{json_tag}]"

    logs.each do |log|
      assert_equal "1234", log["request_id"]
      assert_equal ["tag1"], log["tags"]
    end
  end

  # With a single tag, text in the message can match the full list of tags
  def test_message_text_resembling_the_only_tag_is_kept
    @logger.tagged("tag1") { log_exception("array[tag1] kaboom") }

    report = @output.string.lines.map { |l| JSON.parse(l)["msg"] }.join("\n")

    assert_includes report, "RuntimeError (array[tag1] kaboom):"
    refute_includes report, "[tag1] /"
  end

  private

  def log_exception(message)
    app = ActionDispatch::DebugExceptions.new(->(_env) { raise message })
    env = Rack::MockRequest.env_for(
      "/",
      "action_dispatch.logger" => @logger,
      "action_dispatch.show_exceptions" => :all,
      "action_dispatch.show_detailed_exceptions" => false
    )

    # With detailed exceptions off, the middleware logs and then re-raises
    assert_raises(RuntimeError) { app.call(env) }
  end
end
