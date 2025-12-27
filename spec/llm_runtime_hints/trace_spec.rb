# frozen_string_literal: true

RSpec.describe LlmRuntimeHints::Trace do
  let(:root_span) do
    LlmRuntimeHints::Span.new(
      name: "Root#method",
      start_time: Time.now,
      end_time: Time.now + 0.5
    )
  end

  describe "#initialize" do
    it "sets default timestamp" do
      trace = described_class.new
      expect(trace.timestamp).to be_within(1).of(Time.now)
    end

    it "accepts all attributes" do
      trace = described_class.new(
        trace_id: "abc123",
        root_span: root_span,
        endpoint: "/api/users",
        http_method: "GET"
      )

      expect(trace.trace_id).to eq("abc123")
      expect(trace.root_span).to eq(root_span)
      expect(trace.endpoint).to eq("/api/users")
      expect(trace.http_method).to eq("GET")
    end
  end

  describe "#duration_ms" do
    it "returns root span duration" do
      trace = described_class.new(root_span: root_span)
      expect(trace.duration_ms).to be_within(50).of(500)
    end

    it "returns nil without root span" do
      trace = described_class.new
      expect(trace.duration_ms).to be_nil
    end
  end

  describe "#all_spans" do
    it "returns empty array without root span" do
      trace = described_class.new
      expect(trace.all_spans).to eq([])
    end

    it "returns all spans in the tree" do
      child1 = LlmRuntimeHints::Span.new(name: "Child1")
      child2 = LlmRuntimeHints::Span.new(name: "Child2")
      grandchild = LlmRuntimeHints::Span.new(name: "Grandchild")

      root_span.add_child(child1)
      root_span.add_child(child2)
      child1.add_child(grandchild)

      trace = described_class.new(root_span: root_span)
      all_spans = trace.all_spans

      expect(all_spans.size).to eq(4)
      expect(all_spans.map(&:name)).to include("Root#method", "Child1", "Child2", "Grandchild")
    end
  end

  describe "#to_llm_format" do
    it "returns formatted string for LLM" do
      trace = described_class.new(
        root_span: root_span,
        endpoint: "/api/users",
        http_method: "GET"
      )

      format = trace.to_llm_format

      expect(format).to include("Request: GET /api/users")
      expect(format).to include("Total Duration:")
      expect(format).to include("Call Tree:")
      expect(format).to include("Root#method")
    end

    it "returns message when no trace data" do
      trace = described_class.new
      expect(trace.to_llm_format).to eq("No trace data available")
    end
  end

  describe "#to_h" do
    it "returns a hash representation" do
      trace = described_class.new(
        trace_id: "abc123",
        root_span: root_span,
        endpoint: "/api/users",
        http_method: "GET"
      )

      hash = trace.to_h

      expect(hash[:trace_id]).to eq("abc123")
      expect(hash[:endpoint]).to eq("/api/users")
      expect(hash[:http_method]).to eq("GET")
      expect(hash[:root_span]).to be_a(Hash)
    end
  end
end
