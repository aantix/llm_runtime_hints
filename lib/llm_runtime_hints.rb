# frozen_string_literal: true

require "concurrent"
require "fileutils"

require_relative "llm_runtime_hints/version"
require_relative "llm_runtime_hints/configuration"
require_relative "llm_runtime_hints/span"
require_relative "llm_runtime_hints/trace"
require_relative "llm_runtime_hints/trace_store"
require_relative "llm_runtime_hints/tracer"
require_relative "llm_runtime_hints/prompt_builder"
require_relative "llm_runtime_hints/analyzer"
require_relative "llm_runtime_hints/adapters/base"
require_relative "llm_runtime_hints/adapters/rails_adapter"
require_relative "llm_runtime_hints/adapters/datadog_adapter"
require_relative "llm_runtime_hints/adapters/sentry_adapter"

# Load Railtie if Rails is available
require_relative "llm_runtime_hints/railtie" if defined?(Rails::Railtie)

module LlmRuntimeHints
  class Error < StandardError; end

  class << self
    # Configuration
    def config
      @config ||= Configuration.new
    end

    def configure
      yield(config)
    end

    def reset_config!
      @config = Configuration.new
    end

    # Trace storage
    def trace_store
      @trace_store ||= TraceStore.new(max_size: config.max_traces)
    end

    def reset_trace_store!
      @trace_store = TraceStore.new(max_size: config.max_traces)
    end

    # Runtime toggle (thread-safe, no restart required)
    def runtime_enabled
      @runtime_enabled ||= Concurrent::AtomicBoolean.new(false)
    end

    # File-based toggle path
    def toggle_file_path
      if defined?(Rails) && Rails.root
        Rails.root.join("tmp", "llm_hints_enabled")
      else
        File.join(Dir.pwd, "tmp", "llm_hints_enabled")
      end
    end

    # Enable tracing
    def enable!
      runtime_enabled.make_true
      FileUtils.mkdir_p(File.dirname(toggle_file_path))
      FileUtils.touch(toggle_file_path)
      puts "LlmRuntimeHints tracing ENABLED"
      puts "Toggle file: #{toggle_file_path}"
      true
    end

    # Disable tracing
    def disable!
      runtime_enabled.make_false
      FileUtils.rm_f(toggle_file_path)
      puts "LlmRuntimeHints tracing DISABLED"
      true
    end

    # Check if tracing is enabled
    # Priority: Per-request header > ENV > File > Runtime flag > Config
    def enabled?
      # ENV takes priority (set at server start)
      return true if ENV["LLM_RUNTIME_HINTS_ENABLED"] == "true"

      # File-based toggle (can be changed without restart)
      return true if File.exist?(toggle_file_path)

      # Runtime flag (programmatic toggle)
      return true if runtime_enabled.true?

      # Config default
      config.enabled
    end

    # Adapter helpers
    def adapter
      case config.adapter
      when :rails
        Adapters::RailsAdapter
      when :datadog
        Adapters::DatadogAdapter
      when :sentry
        Adapters::SentryAdapter
      else
        raise Error, "Unknown adapter: #{config.adapter}"
      end
    end

    # Quick analysis helper
    def analyze_recent(limit = 5)
      traces = trace_store.recent(limit)
      return "No traces captured." if traces.empty?

      analyzer = Analyzer.new
      traces.map { |t| analyzer.analyze(t) }.join("\n\n")
    end

    # Quick trace for a block
    def trace(name: "block")
      tracer = Tracer.new(config)
      tracer.enable { yield }
      trace = tracer.build_trace
      trace.endpoint = name
      trace.http_method = "TRACE"
      trace_store.store(trace)
      trace
    end
  end
end
