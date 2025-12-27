# frozen_string_literal: true

RSpec.describe LlmRuntimeHints do
  before do
    described_class.reset_config!
    described_class.reset_trace_store!
    # Ensure clean state
    FileUtils.rm_f(described_class.toggle_file_path)
  end

  after do
    FileUtils.rm_f(described_class.toggle_file_path)
  end

  it "has a version number" do
    expect(LlmRuntimeHints::VERSION).not_to be_nil
  end

  describe ".config" do
    it "returns a Configuration instance" do
      expect(described_class.config).to be_a(LlmRuntimeHints::Configuration)
    end

    it "returns the same instance on multiple calls" do
      expect(described_class.config).to equal(described_class.config)
    end
  end

  describe ".configure" do
    it "yields the configuration" do
      described_class.configure do |config|
        config.adapter = :datadog
        config.max_traces = 50
      end

      expect(described_class.config.adapter).to eq(:datadog)
      expect(described_class.config.max_traces).to eq(50)
    end
  end

  describe ".enabled?" do
    it "returns false by default" do
      expect(described_class.enabled?).to be false
    end

    it "returns true when config.enabled is true" do
      described_class.config.enabled = true
      expect(described_class.enabled?).to be true
    end

    it "returns true when ENV is set" do
      allow(ENV).to receive(:[]).with("LLM_RUNTIME_HINTS_ENABLED").and_return("true")
      expect(described_class.enabled?).to be true
    end

    it "returns true when toggle file exists" do
      FileUtils.mkdir_p(File.dirname(described_class.toggle_file_path))
      FileUtils.touch(described_class.toggle_file_path)
      expect(described_class.enabled?).to be true
    end
  end

  describe ".enable! and .disable!" do
    it "enables tracing and creates toggle file" do
      expect { described_class.enable! }.to output(/ENABLED/).to_stdout
      expect(described_class.enabled?).to be true
      expect(File.exist?(described_class.toggle_file_path)).to be true
    end

    it "disables tracing and removes toggle file" do
      described_class.enable!
      expect { described_class.disable! }.to output(/DISABLED/).to_stdout
      expect(File.exist?(described_class.toggle_file_path)).to be false
    end
  end

  describe ".trace_store" do
    it "returns a TraceStore instance" do
      expect(described_class.trace_store).to be_a(LlmRuntimeHints::TraceStore)
    end
  end

  describe ".trace" do
    it "captures a trace for a block" do
      trace = described_class.trace(name: "test_block") do
        1 + 1
      end

      expect(trace).to be_a(LlmRuntimeHints::Trace)
      expect(trace.endpoint).to eq("test_block")
      expect(described_class.trace_store.size).to eq(1)
    end
  end

  describe ".adapter" do
    it "returns RailsAdapter by default" do
      expect(described_class.adapter).to eq(LlmRuntimeHints::Adapters::RailsAdapter)
    end

    it "returns DatadogAdapter when configured" do
      described_class.config.adapter = :datadog
      expect(described_class.adapter).to eq(LlmRuntimeHints::Adapters::DatadogAdapter)
    end

    it "returns SentryAdapter when configured" do
      described_class.config.adapter = :sentry
      expect(described_class.adapter).to eq(LlmRuntimeHints::Adapters::SentryAdapter)
    end

    it "raises error for unknown adapter" do
      described_class.config.adapter = :unknown
      expect { described_class.adapter }.to raise_error(LlmRuntimeHints::Error)
    end
  end
end
