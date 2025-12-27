# frozen_string_literal: true

require "rails/railtie"

module LlmRuntimeHints
  class Railtie < Rails::Railtie
    # ONLY load middleware in development - zero production impact
    # Gem should be in development group: gem "llm_runtime_hints", group: :development
    initializer "llm_runtime_hints.middleware" do |app|
      if Rails.env.development? && LlmRuntimeHints.config.adapter == :rails
        app.middleware.use Adapters::RailsAdapter::Middleware
      end
    end

    rake_tasks do
      namespace :llm_hints do
        desc "Enable tracing (creates tmp/llm_hints_enabled)"
        task enable: :environment do
          LlmRuntimeHints.enable!
        end

        desc "Disable tracing (removes tmp/llm_hints_enabled)"
        task disable: :environment do
          LlmRuntimeHints.disable!
        end

        desc "Show tracing status"
        task status: :environment do
          if LlmRuntimeHints.enabled?
            puts "Tracing is ENABLED"
            puts "Toggle file: #{LlmRuntimeHints.toggle_file_path}"
          else
            puts "Tracing is DISABLED"
            puts "To enable: touch #{LlmRuntimeHints.toggle_file_path}"
          end
        end

        desc "List captured traces"
        task list: :environment do
          traces = LlmRuntimeHints.trace_store.recent(20)
          if traces.empty?
            puts "No traces captured."
            puts ""
            puts "To capture traces:"
            puts "  1. Enable tracing: touch tmp/llm_hints_enabled"
            puts "  2. Make requests to your application"
            puts "  3. Run this task again"
          else
            puts "Recent traces (#{traces.size}):"
            puts "-" * 60
            traces.each do |t|
              puts "#{t.http_method.ljust(6)} #{t.endpoint.ljust(40)} #{t.duration_ms}ms"
            end
          end
        end

        desc "Analyze recent request traces"
        task analyze: :environment do
          traces = LlmRuntimeHints.trace_store.recent(5)
          if traces.empty?
            puts "No traces captured."
            puts "Enable tracing with: touch tmp/llm_hints_enabled"
            puts "Then make some requests to your application."
            next
          end

          analyzer = LlmRuntimeHints::Analyzer.new
          traces.each do |trace|
            puts analyzer.analyze(trace)
            puts ""
          end
        end

        desc "Analyze traces for a specific endpoint"
        task :analyze_endpoint, [:endpoint] => :environment do |_t, args|
          unless args[:endpoint]
            puts "Usage: rake llm_hints:analyze_endpoint[/your/endpoint]"
            next
          end

          traces = LlmRuntimeHints.trace_store.find_all_by_endpoint(args[:endpoint])
          if traces.empty?
            puts "No traces found for endpoint: #{args[:endpoint]}"
            puts ""
            puts "Available endpoints:"
            LlmRuntimeHints.trace_store.all.map(&:endpoint).uniq.each do |ep|
              puts "  #{ep}"
            end
            next
          end

          analyzer = LlmRuntimeHints::Analyzer.new
          trace = traces.first
          puts analyzer.analyze(trace)
        end

        desc "Clear all captured traces"
        task clear: :environment do
          count = LlmRuntimeHints.trace_store.size
          LlmRuntimeHints.trace_store.clear
          puts "Cleared #{count} traces."
        end

        desc "Show trace details in JSON format"
        task :show, [:trace_id] => :environment do |_t, args|
          unless args[:trace_id]
            puts "Usage: rake llm_hints:show[trace_id]"
            next
          end

          trace = LlmRuntimeHints.trace_store.find_by_trace_id(args[:trace_id])
          if trace.nil?
            puts "No trace found with ID: #{args[:trace_id]}"
            next
          end

          require "json"
          puts JSON.pretty_generate(trace.to_h)
        end

        desc "Export traces as OTLP JSON"
        task export: :environment do
          traces = LlmRuntimeHints.trace_store.all
          if traces.empty?
            puts "No traces to export."
            next
          end

          filename = "traces_#{Time.now.strftime('%Y%m%d_%H%M%S')}.json"
          File.write(filename, traces.map(&:to_h).to_json)
          puts "Exported #{traces.size} traces to #{filename}"
        end
      end
    end
  end
end
