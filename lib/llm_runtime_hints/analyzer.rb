# frozen_string_literal: true

require "ruby_llm"

module LlmRuntimeHints
  # Sends traces to LLM for performance analysis
  class Analyzer
    attr_reader :config

    def initialize(config = LlmRuntimeHints.config)
      @config = config
      setup_llm
    end

    def analyze(trace)
      prompt = PromptBuilder.build(trace, config.prompt_template)
      response = @chat.ask(prompt)
      format_response(response, trace)
    end

    def analyze_multiple(traces)
      prompt = PromptBuilder.build_comparison(traces)
      response = @chat.ask(prompt)
      format_response(response)
    end

    def summarize(traces)
      prompt = PromptBuilder.build_summary(traces)
      response = @chat.ask(prompt)
      format_response(response)
    end

    private

    def setup_llm
      @chat = RubyLLM.chat(model: config.llm_model)
    rescue StandardError => e
      warn "Warning: Could not initialize LLM (#{e.message}). Analysis will be unavailable."
      @chat = nil
    end

    def format_response(response, trace = nil)
      return "LLM not configured. Please set up ruby_llm with your API key." unless @chat

      output = []
      output << separator
      output << "Performance Analysis"
      output << separator

      if trace
        output << "Endpoint: #{trace.http_method} #{trace.endpoint}"
        output << "Duration: #{trace.duration_ms}ms"
        output << ""
      end

      output << response.content
      output << separator

      output.join("\n")
    end

    def separator
      "=" * 60
    end
  end
end
