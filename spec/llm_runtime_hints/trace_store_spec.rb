# frozen_string_literal: true

RSpec.describe LlmRuntimeHints::TraceStore do
  let(:store) { described_class.new(max_size: 5) }

  def create_trace(endpoint:, http_method: "GET")
    LlmRuntimeHints::Trace.new(
      trace_id: SecureRandom.hex(16),
      endpoint: endpoint,
      http_method: http_method
    )
  end

  describe "#store" do
    it "stores a trace" do
      trace = create_trace(endpoint: "/api/users")
      store.store(trace)
      expect(store.size).to eq(1)
    end

    it "respects max_size limit" do
      6.times { |i| store.store(create_trace(endpoint: "/endpoint#{i}")) }
      expect(store.size).to eq(5)
    end

    it "keeps most recent traces when at limit" do
      6.times { |i| store.store(create_trace(endpoint: "/endpoint#{i}")) }
      endpoints = store.all.map(&:endpoint)
      expect(endpoints).not_to include("/endpoint0")
      expect(endpoints).to include("/endpoint5")
    end
  end

  describe "#find_by_endpoint" do
    it "finds a trace by endpoint" do
      trace = create_trace(endpoint: "/api/users")
      store.store(trace)

      found = store.find_by_endpoint("/api/users")
      expect(found).to eq(trace)
    end

    it "returns nil when not found" do
      expect(store.find_by_endpoint("/nonexistent")).to be_nil
    end
  end

  describe "#find_by_trace_id" do
    it "finds a trace by trace_id" do
      trace = create_trace(endpoint: "/api/users")
      store.store(trace)

      found = store.find_by_trace_id(trace.trace_id)
      expect(found).to eq(trace)
    end

    it "returns nil when not found" do
      expect(store.find_by_trace_id("nonexistent")).to be_nil
    end
  end

  describe "#find_all_by_endpoint" do
    it "finds all traces for an endpoint" do
      3.times { store.store(create_trace(endpoint: "/api/users")) }
      2.times { store.store(create_trace(endpoint: "/api/posts")) }

      found = store.find_all_by_endpoint("/api/users")
      expect(found.size).to eq(3)
    end
  end

  describe "#recent" do
    it "returns most recent traces" do
      5.times { |i| store.store(create_trace(endpoint: "/endpoint#{i}")) }

      recent = store.recent(3)
      expect(recent.size).to eq(3)
      expect(recent.first.endpoint).to eq("/endpoint4")
    end

    it "returns all when limit exceeds size" do
      2.times { |i| store.store(create_trace(endpoint: "/endpoint#{i}")) }

      recent = store.recent(10)
      expect(recent.size).to eq(2)
    end
  end

  describe "#clear" do
    it "removes all traces" do
      3.times { store.store(create_trace(endpoint: "/api/users")) }
      expect(store.size).to eq(3)

      store.clear
      expect(store.size).to eq(0)
    end
  end

  describe "thread safety" do
    it "handles concurrent access" do
      threads = 10.times.map do |i|
        Thread.new do
          10.times { |j| store.store(create_trace(endpoint: "/endpoint#{i}_#{j}")) }
        end
      end

      threads.each(&:join)
      expect(store.size).to eq(5) # max_size
    end
  end
end
