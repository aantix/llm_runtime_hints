# frozen_string_literal: true

require "concurrent"

module LlmRuntimeHints
  # Thread-safe in-memory storage for recent traces
  class TraceStore
    def initialize(max_size: 100)
      @max_size = max_size
      @traces = Concurrent::Array.new
      @mutex = Mutex.new
    end

    def store(trace)
      @mutex.synchronize do
        @traces.unshift(trace)
        @traces.pop while @traces.size > @max_size
      end
      trace
    end

    def find_by_endpoint(endpoint)
      @traces.find { |t| t.endpoint == endpoint }
    end

    def find_by_trace_id(trace_id)
      @traces.find { |t| t.trace_id == trace_id }
    end

    def find_all_by_endpoint(endpoint)
      @traces.select { |t| t.endpoint == endpoint }
    end

    def recent(limit = 10)
      @traces.first(limit)
    end

    def all
      @traces.dup
    end

    def size
      @traces.size
    end

    def clear
      @mutex.synchronize do
        @traces.clear
      end
    end
  end
end
