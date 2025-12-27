# frozen_string_literal: true

module LlmRuntimeHints
  module Adapters
    # Rails adapter using TracePoint and Rack middleware
    class RailsAdapter < Base
      # Rack middleware that wraps requests with tracing
      class Middleware
        def initialize(app)
          @app = app
        end

        def call(env)
          # Check for per-request tracing via header (highest priority)
          trace_this_request = env["HTTP_X_LLM_TRACE"] == "true"

          # Skip tracing if not enabled globally AND no per-request header
          unless trace_this_request || LlmRuntimeHints.enabled?
            return @app.call(env)
          end

          tracer = Tracer.new(LlmRuntimeHints.config)
          status = nil
          headers = nil
          response = nil

          tracer.enable do
            status, headers, response = @app.call(env)
          end

          trace = tracer.build_trace
          trace.endpoint = env["PATH_INFO"]
          trace.http_method = env["REQUEST_METHOD"]

          LlmRuntimeHints.trace_store.store(trace)

          [status, headers, response]
        end
      end

      class << self
        def mcp_instructions
          <<~INSTRUCTIONS
            ## Rails Adapter (Local Development)

            The Rails adapter uses TracePoint to capture method calls during request processing.
            It's automatically enabled via Rack middleware in development.

            ### Enabling Tracing

            **Option A: File-based toggle (recommended)**
            ```bash
            # Enable tracing
            touch tmp/llm_hints_enabled

            # Make requests
            curl http://localhost:3000/your/endpoint

            # Disable when done
            rm tmp/llm_hints_enabled
            ```

            **Option B: Per-request header**
            ```bash
            curl -H "X-LLM-Trace: true" http://localhost:3000/your/endpoint
            ```

            ### Analyzing Traces
            ```bash
            bundle exec rake llm_hints:analyze
            bundle exec rake llm_hints:analyze_endpoint[/your/endpoint]
            bundle exec rake llm_hints:list
            ```
          INSTRUCTIONS
        end

        def parse_spans(_data)
          # Rails adapter captures traces directly, no parsing needed
          raise NotImplementedError, "Rails adapter captures traces directly via TracePoint"
        end
      end
    end
  end
end
