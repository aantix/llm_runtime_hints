# frozen_string_literal: true

module LlmRuntimeHints
  module Adapters
    # Sentry adapter for production trace analysis via MCP
    class SentryAdapter < Base
      # Example MCP tool calls for Claude Code
      MCP_EXAMPLES = {
        list_transactions: {
          tool: "sentry_performance_transactions",
          params: {
            project: "<project_slug>",
            transaction: "<endpoint_path>",
            time_range: "1h"
          }
        },
        get_transaction_spans: {
          tool: "sentry_transaction_spans",
          params: {
            event_id: "<event_id>"
          }
        }
      }.freeze

      class << self
        def mcp_instructions
          <<~INSTRUCTIONS
            ## Fetching Traces from Sentry MCP

            Use these MCP tool calls to fetch performance data from Sentry:

            ### Step 1: List recent transactions for an endpoint
            ```
            Tool: sentry_performance_transactions
            Parameters:
              project: "your-project"
              transaction: "/api/users"
              time_range: "1h"
            ```

            ### Step 2: Get spans for a specific transaction
            ```
            Tool: sentry_transaction_spans
            Parameters:
              event_id: "<event_id from step 1>"
            ```

            ### Step 3: Parse and analyze
            Pass the span data to Ruby for analysis:
            ```ruby
            LlmRuntimeHints::Adapters::SentryAdapter.parse_and_analyze(span_data)
            ```

            ### Direct Analysis
            If you have the span data, you can analyze it directly:
            ```ruby
            trace = LlmRuntimeHints::Adapters::SentryAdapter.build_trace(span_data)
            analyzer = LlmRuntimeHints::Analyzer.new
            puts analyzer.analyze(trace)
            ```
          INSTRUCTIONS
        end

        def parse_spans(sentry_spans)
          return [] unless sentry_spans.is_a?(Array)

          sentry_spans.map do |s_span|
            Span.new(
              trace_id: s_span["trace_id"],
              span_id: s_span["span_id"],
              parent_span_id: s_span["parent_span_id"],
              name: s_span["description"] || s_span["op"],
              kind: map_span_kind(s_span["op"]),
              start_time: parse_timestamp(s_span["start_timestamp"]),
              end_time: parse_timestamp(s_span["timestamp"]),
              status: map_status(s_span["status"]),
              attributes: extract_attributes(s_span)
            )
          end
        end

        def build_trace(sentry_data)
          # Sentry returns transaction with nested spans
          transaction = sentry_data.is_a?(Hash) ? sentry_data : sentry_data.first
          return nil unless transaction

          spans = transaction["spans"] || []
          all_spans = parse_spans(spans)

          # Create root span from transaction
          root = Span.new(
            trace_id: transaction["trace_id"] || transaction["contexts"]&.dig("trace", "trace_id"),
            span_id: transaction["event_id"],
            name: transaction["transaction"],
            kind: :server,
            start_time: parse_timestamp(transaction["start_timestamp"]),
            end_time: parse_timestamp(transaction["timestamp"]),
            status: :ok,
            attributes: extract_transaction_attributes(transaction)
          )

          # Build tree structure
          span_map = all_spans.index_by(&:span_id)
          all_spans.each do |span|
            next unless span.parent_span_id

            parent = span_map[span.parent_span_id]
            if parent
              parent.children.push(span)
            else
              # Parent is root transaction
              root.children.push(span)
            end
          end

          Trace.new(
            trace_id: root.trace_id,
            root_span: root,
            endpoint: transaction["transaction"],
            http_method: extract_http_method(transaction),
            timestamp: root.start_time
          )
        end

        private

        def parse_timestamp(timestamp)
          return nil unless timestamp

          if timestamp.is_a?(Numeric)
            Time.at(timestamp)
          else
            Time.parse(timestamp.to_s)
          end
        rescue ArgumentError
          nil
        end

        def map_span_kind(op)
          case op
          when /^http/ then :client
          when /^db/ then :client
          when "transaction" then :server
          else :internal
          end
        end

        def map_status(status)
          case status
          when "ok", "cancelled" then :ok
          when nil then :unset
          else :error
          end
        end

        def extract_attributes(s_span)
          attrs = {}
          attrs.merge!(s_span["data"] || {})
          attrs["op"] = s_span["op"] if s_span["op"]
          attrs
        end

        def extract_transaction_attributes(transaction)
          attrs = {}
          attrs.merge!(transaction["tags"] || {})
          attrs.merge!(transaction["extra"] || {})
          attrs
        end

        def extract_http_method(transaction)
          transaction.dig("request", "method") ||
            transaction.dig("tags", "http.method") ||
            "GET"
        end
      end
    end
  end
end
