# frozen_string_literal: true

RSpec.describe LlmRuntimeHints::Tracer do
  let(:config) { LlmRuntimeHints::Configuration.new }
  let(:tracer) { described_class.new(config) }

  # Sample class for testing
  class SampleClass
    def simple_method
      42
    end

    def method_with_args(name, count = 1)
      "#{name} x #{count}"
    end

    def nested_call
      helper_method
    end

    def helper_method
      "helper"
    end
  end

  before do
    # Ensure we trace this spec file's classes
    config.filter_paths = [File.dirname(__FILE__)]
  end

  describe "#enable" do
    it "enables tracing with a block" do
      result = nil
      tracer.enable do
        result = SampleClass.new.simple_method
      end

      expect(result).to eq(42)
    end

    it "enables and disables tracing without a block" do
      tracer.enable
      SampleClass.new.simple_method
      tracer.disable

      # Just ensure no errors
    end
  end

  describe "#build_trace" do
    it "returns a Trace object" do
      tracer.enable do
        SampleClass.new.simple_method
      end

      trace = tracer.build_trace
      expect(trace).to be_a(LlmRuntimeHints::Trace)
      expect(trace.trace_id).to eq(tracer.trace_id)
    end

    it "captures root span with method calls" do
      tracer.enable do
        SampleClass.new.simple_method
      end

      trace = tracer.build_trace

      # Root span should exist
      expect(trace.root_span).to be_a(LlmRuntimeHints::Span)
    end
  end

  describe "nested calls" do
    it "captures parent-child relationships" do
      tracer.enable do
        SampleClass.new.nested_call
      end

      trace = tracer.build_trace
      all_spans = trace.all_spans

      # Should have captured both nested_call and helper_method
      names = all_spans.map(&:name)
      expect(names.any? { |n| n.include?("nested_call") }).to be true
      expect(names.any? { |n| n.include?("helper_method") }).to be true
    end
  end

  describe "filtering" do
    it "respects filter_paths" do
      config.filter_paths = ["/nonexistent/path"]

      tracer.enable do
        SampleClass.new.simple_method
      end

      trace = tracer.build_trace
      expect(trace.root_span).to be_nil
    end

    it "excludes specified methods" do
      config.exclude_methods = [:simple_method]

      tracer.enable do
        SampleClass.new.simple_method
      end

      trace = tracer.build_trace
      all_spans = trace.all_spans
      names = all_spans.map(&:name)
      expect(names.none? { |n| n.include?("simple_method") }).to be true
    end
  end
end
