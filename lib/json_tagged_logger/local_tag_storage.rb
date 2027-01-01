require 'active_support'
require 'active_support/tagged_logging'

module JsonTaggedLogger
  # By default, a formatter's tags are kept in the current thread's storage,
  # where they stay for as long as the thread does. Calling tagged without a
  # block creates a formatter each time, so those keep their tags in the
  # formatter itself, to be garbage collected along with it.
  if defined?(ActiveSupport::TaggedLogging::LocalTagStorage) # Rails >= 6.1
    LocalTagStorage = ActiveSupport::TaggedLogging::LocalTagStorage
  else
    module LocalTagStorage
      def current_tags
        @current_tags ||= []
      end
    end
  end
end
