# frozen_string_literal: true

module LlmRuntimeHints
  module Adapters
    # Datadog adapter for production trace analysis via MCP
    class DatadogAdapter < Base
      # Example MCP tool calls for Claude Code
      MCP_EXAMPLES = {
        list_traces: {
          tool: "datadog_apm_traces",
          params: {
            service: "<service_name>",
            resource: "<endpoint_path>", # e.g., "GET /api/users"
            time_range: "15m",
            limit: 10
          }
        },
        get_trace_spans: {
          tool: "datadog_apm_trace_spans",
          params: {
            trace_id: "<trace_id>"
          }
        }
      }.freeze

      class << self
        def mcp_instructions
          <<~INSTRUCTIONS
            ## Fetching Traces from Datadog MCP

            Use these MCP tool calls to fetch trace data from Datadog:

            ### Step 1: List recent traces for an endpoint
            ```
            Tool: datadog_apm_traces
            Parameters:
              service: "your-rails-app"
              resource: "GET /api/users"
              time_range: "15m"
              limit: 10
            ```

            ### Step 2: Get spans for a specific trace
            ```
            Tool: datadog_apm_trace_spans
            Parameters:
              trace_id: "<trace_id from step 1>"
            ```

            ### Step 3: Parse and analyze
            Pass the span data to Ruby for analysis:
            ```ruby
            LlmRuntimeHints::Adapters::DatadogAdapter.parse_and_analyze(span_data)
            ```

            ### Direct Analysis
            If you have the span data, you can analyze it directly:
            ```ruby
            trace = LlmRuntimeHints::Adapters::DatadogAdapter.build_trace(span_data)
            analyzer = LlmRuntimeHints::Analyzer.new
            puts analyzer.analyze(trace)
            ```
          INSTRUCTIONS
        end

        def parse_spans(datadog_spans)
          return [] unless datadog_spans.is_a?(Array)

          datadog_spans.map do |dd_span|
            Span.new(
              trace_id: dd_span["trace_id"]&.to_s,
              span_id: dd_span["span_id"]&.to_s,
              parent_span_id: dd_span["parent_id"]&.to_s,
              name: dd_span["resource"] || dd_span["name"],
              kind: map_span_kind(dd_span["type"]),
              start_time: parse_time(dd_span["start"]),
              end_time: calculate_end_time(dd_span["start"], dd_span["duration"]),
              status: map_status(dd_span["error"]),
              attributes: extract_attributes(dd_span)
            )
          end
        end

        def build_trace(datadog_spans)
          spans = parse_spans(datadog_spans)
          return nil if spans.empty?

          # Find root span (no parent)
          root = spans.find { |s| s.parent_span_id.nil? || s.parent_span_id == "0" }
          return nil unless root

          # Build tree structure
          span_map = spans.index_by(&:span_id)
          spans.each do |span|
            next if span.parent_span_id.nil? || span.parent_span_id == "0"

            parent = span_map[span.parent_span_id]
            parent&.children&.push(span)
          end

          Trace.new(
            trace_id: root.trace_id,
            root_span: root,
            endpoint: root.name,
            http_method: extract_http_method(root),
            timestamp: root.start_time
          )
        end

        private

        def parse_time(nanoseconds)
          return nil unless nanoseconds

          Time.at(nanoseconds / 1_000_000_000.0)
        end

        def calculate_end_time(start_ns, duration_ns)
          return nil unless start_ns && duration_ns

          Time.at((start_ns + duration_ns) / 1_000_000_000.0)
        end

        def map_span_kind(type)
          case type
          when "web" then :server
          when "http" then :client
          else :internal
          end
        end

        def map_status(error_flag)
          error_flag == 1 ? :error : :ok
        end

        def extract_attributes(dd_span)
          attrs = {}
          attrs.merge!(dd_span["meta"] || {})
          attrs.merge!(dd_span["metrics"]&.transform_values(&:to_s) || {})
          attrs
        end

        def extract_http_method(span)
          span.attributes["http.method"] || "GET"
        end
      end
    end
  end
end
