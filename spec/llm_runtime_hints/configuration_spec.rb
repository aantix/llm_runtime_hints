# frozen_string_literal: true

RSpec.describe LlmRuntimeHints::Configuration do
  let(:config) { described_class.new }

  describe "default values" do
    it "sets enabled to false" do
      expect(config.enabled).to be false
    end

    it "sets adapter to :rails" do
      expect(config.adapter).to eq(:rails)
    end

    it "sets filter_paths to ['app/']" do
      expect(config.filter_paths).to eq(["app/"])
    end

    it "sets include_gems to empty array" do
      expect(config.include_gems).to eq([])
    end

    it "sets exclude_methods with common methods" do
      expect(config.exclude_methods).to include(:to_s, :inspect, :hash)
    end

    it "sets llm_provider to :anthropic" do
      expect(config.llm_provider).to eq(:anthropic)
    end

    it "sets llm_model to claude-sonnet-4" do
      expect(config.llm_model).to eq("claude-sonnet-4")
    end

    it "sets prompt_template to nil" do
      expect(config.prompt_template).to be_nil
    end

    it "sets max_traces to 100" do
      expect(config.max_traces).to eq(100)
    end
  end

  describe "setters" do
    it "allows setting enabled" do
      config.enabled = true
      expect(config.enabled).to be true
    end

    it "allows setting adapter" do
      config.adapter = :datadog
      expect(config.adapter).to eq(:datadog)
    end

    it "allows setting filter_paths" do
      config.filter_paths = ["lib/", "app/"]
      expect(config.filter_paths).to eq(["lib/", "app/"])
    end

    it "allows setting include_gems" do
      config.include_gems = ["activerecord", "sidekiq"]
      expect(config.include_gems).to eq(["activerecord", "sidekiq"])
    end

    it "allows setting exclude_methods" do
      config.exclude_methods = [:foo, :bar]
      expect(config.exclude_methods).to eq([:foo, :bar])
    end

    it "allows setting llm_provider" do
      config.llm_provider = :openai
      expect(config.llm_provider).to eq(:openai)
    end

    it "allows setting llm_model" do
      config.llm_model = "gpt-4"
      expect(config.llm_model).to eq("gpt-4")
    end

    it "allows setting prompt_template" do
      config.prompt_template = "Custom prompt"
      expect(config.prompt_template).to eq("Custom prompt")
    end

    it "allows setting max_traces" do
      config.max_traces = 50
      expect(config.max_traces).to eq(50)
    end
  end
end
