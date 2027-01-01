require 'minitest/autorun'

require 'json'
require 'json_tagged_logger'

class Utf8Test < Minitest::Test
  def test_to_json_replaces_invalid_bytes_in_objects_with_as_json
    object = Object.new
    object.define_singleton_method(:as_json) { |*| { "names" => ["caf\xE9".b] } }

    output = JsonTaggedLogger::Utf8.to_json(object)

    assert_equal({ "names" => ["caf\uFFFD"] }, JSON.parse(output))
  end
end
