# frozen_string_literal: true

require "json"

module LlmRuntimeHints
  # Collection of spans for a single request
  class Trace
    attr_accessor :trace_id, :root_span, :endpoint, :http_method, :timestamp

    def initialize(trace_id: nil, root_span: nil, endpoint: nil, http_method: nil, timestamp: nil)
      @trace_id = trace_id
      @root_span = root_span
      @endpoint = endpoint
      @http_method = http_method
      @timestamp = timestamp || Time.now
    end

    def duration_ms
      root_span&.duration_ms
    end

    # Flatten the span tree to an array
    def all_spans
      return [] unless root_span

      collect_spans(root_span)
    end

    # Convert to a human-readable format for LLM analysis
    def to_llm_format
      return "No trace data available" unless root_span

      lines = []
      lines << "Request: #{http_method} #{endpoint}"
      lines << "Total Duration: #{duration_ms}ms"
      lines << "Timestamp: #{timestamp.iso8601}"
      lines << ""
      lines << "Call Tree:"
      lines << root_span.to_tree_string(indent: 0)
      lines.join("\n")
    end

    # Export as OTLP-compatible JSON
    def to_otlp_json
      {
        resourceSpans: [
          {
            resource: {
              attributes: [
                { key: "service.name", value: { stringValue: "rails-app" } }
              ]
            },
            scopeSpans: [
              {
                scope: { name: "llm_runtime_hints" },
                spans: all_spans.map(&:to_h)
              }
            ]
          }
        ]
      }.to_json
    end

    def to_h
      {
        trace_id: trace_id,
        endpoint: endpoint,
        http_method: http_method,
        timestamp: timestamp&.iso8601,
        duration_ms: duration_ms,
        root_span: root_span&.to_h
      }
    end

    private

    def collect_spans(span, result = [])
      result << span
      span.children.each { |child| collect_spans(child, result) }
      result
    end
  end
end
