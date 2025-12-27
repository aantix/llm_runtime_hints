# frozen_string_literal: true

module LlmRuntimeHints
  class Configuration
    # Tracing is OFF by default (TracePoint is slow)
    attr_accessor :enabled

    # Adapter selection: :rails, :datadog, :sentry
    attr_accessor :adapter

    # Filtering (Rails adapter only)
    attr_accessor :filter_paths
    attr_accessor :include_gems
    attr_accessor :exclude_methods

    # LLM settings (for ruby_llm)
    attr_accessor :llm_provider
    attr_accessor :llm_model
    attr_accessor :prompt_template

    # Storage settings
    attr_accessor :max_traces

    def initialize
      @enabled = false
      @adapter = :rails
      @filter_paths = ["app/"]
      @include_gems = []
      @exclude_methods = %i[to_s inspect hash == eql? class object_id __id__ __send__]
      @llm_provider = :anthropic
      @llm_model = "claude-sonnet-4"
      @prompt_template = nil
      @max_traces = 100
    end
  end
end
