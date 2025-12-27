# frozen_string_literal: true

require "securerandom"

module LlmRuntimeHints
  # OpenTelemetry-compatible span representation
  # Matches OTEL spec for consistency with Datadog/Sentry
  class Span
    attr_accessor :trace_id,        # 16-byte hex string (shared across trace)
                  :span_id,         # 8-byte hex string (unique per span)
                  :parent_span_id,  # nil for root span
                  :name,            # "ClassName#method_name"
                  :kind,            # :internal, :server, :client
                  :start_time,      # Time object
                  :end_time,        # Time object
                  :status,          # :unset, :ok, :error
                  :attributes,      # Hash of key-value pairs
                  :events,          # Array of {name:, timestamp:, attributes:}
                  :children         # Array of child Spans

    # Standard attribute keys (OTEL semantic conventions)
    CODE_FUNCTION = "code.function"
    CODE_NAMESPACE = "code.namespace"
    CODE_FILEPATH = "code.filepath"
    CODE_LINENO = "code.lineno"
    METHOD_PARAMETERS = "method.parameters"
    METHOD_RETURN_VALUE = "method.return_value"

    def initialize(
      trace_id: nil,
      span_id: nil,
      parent_span_id: nil,
      name: nil,
      kind: :internal,
      start_time: nil,
      end_time: nil,
      status: :unset,
      attributes: {},
      events: [],
      children: []
    )
      @trace_id = trace_id || generate_trace_id
      @span_id = span_id || generate_span_id
      @parent_span_id = parent_span_id
      @name = name
      @kind = kind
      @start_time = start_time
      @end_time = end_time
      @status = status
      @attributes = attributes
      @events = events
      @children = children
    end

    def duration_ms
      return nil unless start_time && end_time

      ((end_time - start_time) * 1000).round(2)
    end

    def root?
      parent_span_id.nil?
    end

    def add_child(span)
      span.parent_span_id = span_id
      span.trace_id = trace_id
      children << span
      span
    end

    def add_event(name, timestamp: Time.now, attributes: {})
      events << { name: name, timestamp: timestamp, attributes: attributes }
    end

    def set_attribute(key, value)
      attributes[key] = value
    end

    def to_h
      {
        trace_id: trace_id,
        span_id: span_id,
        parent_span_id: parent_span_id,
        name: name,
        kind: kind,
        start_time: start_time&.iso8601(6),
        end_time: end_time&.iso8601(6),
        duration_ms: duration_ms,
        status: status,
        attributes: attributes,
        events: events.map { |e| { name: e[:name], timestamp: e[:timestamp]&.iso8601(6), attributes: e[:attributes] } },
        children: children.map(&:to_h)
      }
    end

    def to_tree_string(indent: 0)
      prefix = "  " * indent
      duration = duration_ms ? "(#{duration_ms}ms)" : ""
      lines = ["#{prefix}#{name} #{duration}"]

      if attributes[METHOD_PARAMETERS]&.any?
        params = attributes[METHOD_PARAMETERS].map { |k, v| "#{k}: #{v}" }.join(", ")
        lines << "#{prefix}  params: #{params}"
      end

      if attributes[METHOD_RETURN_VALUE]
        lines << "#{prefix}  => #{attributes[METHOD_RETURN_VALUE]}"
      end

      children.each do |child|
        lines << child.to_tree_string(indent: indent + 1)
      end

      lines.join("\n")
    end

    private

    def generate_trace_id
      SecureRandom.hex(16)
    end

    def generate_span_id
      SecureRandom.hex(8)
    end
  end
end
