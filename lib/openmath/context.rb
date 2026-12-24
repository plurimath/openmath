# frozen_string_literal: true

module Openmath
  # The per-Ractor operating state that is not global read-only content:
  # the parsed RelaxNG schemas. Contexts are never shared between Ractors.
  class Context
    SCOPE_KEY = :openmath_context_scope
    DEFAULT_KEY = :openmath_default_context
    DEFAULT_LOCK = Mutex.new

    class << self
      # The Context in effect: the innermost Context.with binding, else the
      # Ractor's default Context.
      def current
        Thread.current[SCOPE_KEY] || default
      end

      def with(context)
        previous = Thread.current[SCOPE_KEY]
        Thread.current[SCOPE_KEY] = context
        yield context
      ensure
        Thread.current[SCOPE_KEY] = previous
      end

      # Deep-freezes +value+ so that it can be read from non-main Ractors.
      def share(value)
        defined?(Ractor) ? Ractor.make_shareable(value) : value
      end

      def default
        if !defined?(Ractor) || Ractor.current == Ractor.main
          DEFAULT_LOCK.synchronize { @default ||= new }
        else
          Ractor.current[DEFAULT_KEY] ||= new
        end
      end
    end

    def initialize
      @lock = Mutex.new
      @store = {}
    end

    # The per-Ractor value for +key+, computed once on first use.
    def fetch(key)
      @lock.synchronize do
        return @store[key] if @store.key?(key)

        @store[key] = yield
      end
    end
  end
end
