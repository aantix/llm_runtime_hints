# frozen_string_literal: true

RSpec.describe LlmRuntimeHints::Span do
  describe "#initialize" do
    it "generates trace_id and span_id automatically" do
      span = described_class.new(name: "test")
      expect(span.trace_id).to match(/\A[a-f0-9]{32}\z/)
      expect(span.span_id).to match(/\A[a-f0-9]{16}\z/)
    end

    it "accepts custom trace_id and span_id" do
      span = described_class.new(
        trace_id: "abc123",
        span_id: "def456",
        name: "test"
      )
      expect(span.trace_id).to eq("abc123")
      expect(span.span_id).to eq("def456")
    end

    it "sets default values" do
      span = described_class.new
      expect(span.kind).to eq(:internal)
      expect(span.status).to eq(:unset)
      expect(span.attributes).to eq({})
      expect(span.events).to eq([])
      expect(span.children).to eq([])
    end
  end

  describe "#duration_ms" do
    it "calculates duration from start and end times" do
      span = described_class.new(
        start_time: Time.now,
        end_time: Time.now + 0.5
      )
      expect(span.duration_ms).to be_within(50).of(500)
    end

    it "returns nil if times are not set" do
      span = described_class.new
      expect(span.duration_ms).to be_nil
    end
  end

  describe "#root?" do
    it "returns true when parent_span_id is nil" do
      span = described_class.new
      expect(span.root?).to be true
    end

    it "returns false when parent_span_id is set" do
      span = described_class.new(parent_span_id: "parent123")
      expect(span.root?).to be false
    end
  end

  describe "#add_child" do
    it "adds a child span and sets parent relationship" do
      parent = described_class.new(name: "parent")
      child = described_class.new(name: "child")

      parent.add_child(child)

      expect(parent.children).to include(child)
      expect(child.parent_span_id).to eq(parent.span_id)
      expect(child.trace_id).to eq(parent.trace_id)
    end
  end

  describe "#add_event" do
    it "adds an event with timestamp and attributes" do
      span = described_class.new
      span.add_event("test_event", attributes: { key: "value" })

      expect(span.events.size).to eq(1)
      expect(span.events.first[:name]).to eq("test_event")
      expect(span.events.first[:attributes]).to eq({ key: "value" })
    end
  end

  describe "#set_attribute" do
    it "sets an attribute" do
      span = described_class.new
      span.set_attribute("key", "value")
      expect(span.attributes["key"]).to eq("value")
    end
  end

  describe "#to_h" do
    it "returns a hash representation" do
      span = described_class.new(
        name: "test",
        start_time: Time.now,
        end_time: Time.now + 0.1
      )

      hash = span.to_h

      expect(hash[:name]).to eq("test")
      expect(hash[:trace_id]).to be_a(String)
      expect(hash[:span_id]).to be_a(String)
      expect(hash[:duration_ms]).to be_a(Numeric)
    end
  end

  describe "#to_tree_string" do
    it "returns a formatted tree string" do
      parent = described_class.new(
        name: "Parent#method",
        start_time: Time.now,
        end_time: Time.now + 0.1
      )
      child = described_class.new(
        name: "Child#method",
        start_time: Time.now,
        end_time: Time.now + 0.05
      )
      parent.add_child(child)

      tree = parent.to_tree_string

      expect(tree).to include("Parent#method")
      expect(tree).to include("Child#method")
    end
  end
end
