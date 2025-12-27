# frozen_string_literal: true

module LlmRuntimeHints
  # Builds prompts for LLM analysis of traces
  class PromptBuilder
    DEFAULT_PROMPT = <<~PROMPT
      You are a Ruby on Rails performance expert. Analyze this request trace and provide specific, actionable performance recommendations.

      ## Request Information
      Endpoint: %<endpoint>s (%<http_method>s)
      Total Duration: %<duration_ms>s ms
      Timestamp: %<timestamp>s

      ## Call Tree
      %<call_tree>s

      ## Analysis Instructions
      Please analyze this trace and identify:

      1. **N+1 Query Patterns**: Look for repeated similar method calls that suggest N+1 database queries. Identify the specific methods and suggest eager loading or batching solutions.

      2. **Slow Method Calls**: Identify methods taking more than 10ms and suggest optimizations (caching, algorithm improvements, lazy loading).

      3. **Unnecessary Computations**: Find methods being called multiple times with the same inputs that could be memoized.

      4. **Caching Opportunities**: Identify data that could benefit from Rails caching (fragment caching, low-level caching, HTTP caching).

      5. **Database Optimization**: Suggest index additions, query restructuring, or denormalization where beneficial.

      6. **Memory Concerns**: Identify potential memory bloat from large object allocations or retained references.

      ## Response Format
      Provide your analysis in this format:

      ### Summary
      [1-2 sentence overview of the main performance issues]

      ### Critical Issues (High Impact)
      - [Issue with specific method/line reference and fix]

      ### Recommended Optimizations (Medium Impact)
      - [Optimization with implementation suggestion]

      ### Minor Improvements (Low Impact)
      - [Small improvements that add up]

      ### Code Examples
      [Provide specific Ruby code snippets for the top 2-3 recommendations]
    PROMPT

    class << self
      def build(trace, custom_template = nil)
        template = custom_template || DEFAULT_PROMPT

        format(
          template,
          endpoint: trace.endpoint || "Unknown",
          http_method: trace.http_method || "GET",
          duration_ms: trace.duration_ms || "N/A",
          timestamp: trace.timestamp&.iso8601 || "N/A",
          call_tree: trace.to_llm_format
        )
      end

      def build_comparison(traces)
        <<~PROMPT
          Compare these #{traces.length} request traces for the same endpoint and identify:
          1. Performance variations between requests
          2. Common bottlenecks across all requests
          3. Anomalies in specific requests

          #{traces.map.with_index { |t, i| "## Trace #{i + 1}\n#{t.to_llm_format}" }.join("\n\n")}
        PROMPT
      end

      def build_summary(traces)
        <<~PROMPT
          Analyze these #{traces.length} traces and provide a summary:
          1. Most common performance patterns
          2. Endpoints that need attention
          3. Overall recommendations for the application

          ## Trace Summaries
          #{traces.map { |t| "- #{t.http_method} #{t.endpoint}: #{t.duration_ms}ms" }.join("\n")}
        PROMPT
      end
    end
  end
end
