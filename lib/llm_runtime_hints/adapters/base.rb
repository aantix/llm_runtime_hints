# frozen_string_literal: true

module LlmRuntimeHints
  module Adapters
    # Base class for all adapters
    class Base
      class << self
        def mcp_instructions
          raise NotImplementedError, "Subclass must implement mcp_instructions"
        end

        def parse_and_analyze(data)
          trace = parse_spans(data)
          analyzer = Analyzer.new
          analyzer.analyze(trace)
        end

        def parse_spans(_data)
          raise NotImplementedError, "Subclass must implement parse_spans"
        end
      end
    end
  end
end
