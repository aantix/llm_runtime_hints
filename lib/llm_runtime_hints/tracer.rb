# frozen_string_literal: true

module LlmRuntimeHints
  # TracePoint wrapper that captures method calls and builds a span tree
  class Tracer
    attr_reader :root_span, :trace_id

    def initialize(config = LlmRuntimeHints.config)
      @config = config
      @trace_id = SecureRandom.hex(16)
      @call_stack = []
      @root_span = nil
      @start_times = {}
      @tracepoint = nil
    end

    def enable
      setup_tracepoint
      @tracepoint.enable

      if block_given?
        begin
          yield
        ensure
          disable
        end
      end
    end

    def disable
      @tracepoint&.disable
    end

    def build_trace
      Trace.new(
        trace_id: @trace_id,
        root_span: @root_span,
        timestamp: Time.now
      )
    end

    private

    def setup_tracepoint
      @tracepoint = TracePoint.new(:call, :return) do |tp|
        next unless should_trace?(tp.path)
        next if excluded_method?(tp.method_id)

        case tp.event
        when :call
          handle_call(tp)
        when :return
          handle_return(tp)
        end
      end
    end

    def handle_call(tp)
      span = Span.new(
        trace_id: @trace_id,
        name: span_name(tp),
        kind: :internal,
        start_time: Time.now,
        attributes: build_attributes(tp)
      )

      @start_times[span.span_id] = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      if @call_stack.empty?
        @root_span = span
      else
        parent = @call_stack.last
        parent.add_child(span)
      end

      @call_stack.push(span)
    end

    def handle_return(tp)
      return if @call_stack.empty?

      span = @call_stack.pop
      span.end_time = Time.now

      # Capture return value (safely)
      span.set_attribute(Span::METHOD_RETURN_VALUE, safe_inspect(tp.return_value))
      span.status = :ok
    end

    def should_trace?(path)
      return false if path.nil?

      # Check filter paths (app/ by default)
      in_filter_path = @config.filter_paths.any? { |fp| path.include?(fp) }
      return true if in_filter_path

      # Check included gems
      @config.include_gems.any? { |gem_name| path.include?("/gems/#{gem_name}") }
    end

    def excluded_method?(method_id)
      @config.exclude_methods.include?(method_id)
    end

    def span_name(tp)
      klass = tp.defined_class
      method = tp.method_id

      if klass.is_a?(Class)
        "#{klass.name}##{method}"
      elsif klass.is_a?(Module)
        "#{klass.name}.#{method}"
      else
        "#{klass}##{method}"
      end
    end

    def build_attributes(tp)
      attrs = {
        Span::CODE_FUNCTION => tp.method_id.to_s,
        Span::CODE_NAMESPACE => tp.defined_class.to_s,
        Span::CODE_FILEPATH => tp.path,
        Span::CODE_LINENO => tp.lineno
      }

      # Capture parameters if binding is available
      if tp.binding
        params = extract_parameters(tp)
        attrs[Span::METHOD_PARAMETERS] = params unless params.empty?
      end

      attrs
    end

    def extract_parameters(tp)
      return {} unless tp.binding

      params = {}
      begin
        # Get parameter definitions
        method_params = tp.parameters
        method_params.each do |type, name|
          next unless name # Skip unnamed parameters

          begin
            value = tp.binding.local_variable_get(name)
            params[name.to_s] = safe_inspect(value)
          rescue NameError
            # Parameter not yet bound
          end
        end
      rescue StandardError
        # Ignore errors in parameter extraction
      end
      params
    end

    def safe_inspect(value, max_length: 200)
      inspected = value.inspect
      if inspected.length > max_length
        "#{inspected[0...max_length]}..."
      else
        inspected
      end
    rescue StandardError
      "<uninspectable>"
    end
  end
end
