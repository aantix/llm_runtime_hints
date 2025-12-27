# LLM Runtime Hints

A Ruby gem that captures runtime call traces from Rails applications and feeds them to LLMs for performance suggestions. Designed for local development tracing and production APM integration.

## Features

- **TracePoint-based tracing** for Rails applications (development only)
- **OpenTelemetry-compatible spans** for consistency with Datadog/Sentry
- **LLM-powered analysis** via ruby_llm (supports OpenAI, Anthropic, and more)
- **Zero production impact** - middleware only loads in development
- **File-based toggle** - enable/disable tracing without server restart
- **APM adapters** for Datadog and Sentry (via MCP integration)

## Installation

Add to your application's Gemfile in the **development group**:

```ruby
group :development do
  gem "llm_runtime_hints"
end
```

Then run:

```bash
bundle install
```

## Configuration

Create an initializer at `config/initializers/llm_runtime_hints.rb`:

```ruby
LlmRuntimeHints.configure do |config|
  # Adapter selection: :rails (default), :datadog, :sentry
  config.adapter = :rails

  # Filtering - only trace code in these paths (default: ["app/"])
  config.filter_paths = ["app/"]

  # Optionally include specific gems in traces
  config.include_gems = ["activerecord"]

  # Methods to exclude from tracing
  config.exclude_methods = %i[to_s inspect hash == eql?]

  # LLM settings (for ruby_llm)
  config.llm_provider = :anthropic
  config.llm_model = "claude-sonnet-4"

  # Optional: Custom prompt template
  # config.prompt_template = "Your custom prompt here..."

  # Maximum traces to store (default: 100)
  config.max_traces = 100
end
```

Configure ruby_llm with your API key:

```ruby
# config/initializers/ruby_llm.rb
RubyLLM.configure do |config|
  config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"]
  # or
  config.openai_api_key = ENV["OPENAI_API_KEY"]
end
```

## Usage

### Enabling Tracing

Tracing is **disabled by default** (TracePoint has performance overhead). Enable it using one of these methods:

#### Option A: File-based toggle (Recommended)

```bash
# Enable tracing (no restart needed)
touch tmp/llm_hints_enabled

# Make requests to your application
curl http://localhost:3000/api/users

# Disable when done
rm tmp/llm_hints_enabled
```

#### Option B: Per-request header

```bash
# Trace only this specific request
curl -H "X-LLM-Trace: true" http://localhost:3000/api/users
```

#### Option C: Environment variable (requires restart)

```bash
LLM_RUNTIME_HINTS_ENABLED=true rails s
```

#### Option D: Programmatic toggle

```ruby
# In Rails console
LlmRuntimeHints.enable!
# ... make requests ...
LlmRuntimeHints.disable!
```

### Analyzing Traces

```bash
# List captured traces
bundle exec rake llm_hints:list

# Analyze recent traces
bundle exec rake llm_hints:analyze

# Analyze specific endpoint
bundle exec rake llm_hints:analyze_endpoint[/api/users]

# Check tracing status
bundle exec rake llm_hints:status

# Clear all traces
bundle exec rake llm_hints:clear

# Export traces as JSON
bundle exec rake llm_hints:export
```

### Programmatic Usage

```ruby
# Trace a specific block
trace = LlmRuntimeHints.trace(name: "my_operation") do
  # Your code here
  User.find(1).posts.includes(:comments)
end

# Analyze recent traces
puts LlmRuntimeHints.analyze_recent(5)

# Access trace store directly
traces = LlmRuntimeHints.trace_store.recent(10)
traces.each do |t|
  puts "#{t.http_method} #{t.endpoint}: #{t.duration_ms}ms"
end
```

## Claude Code Integration

Add this gem to your project's `AGENTS.md` file for Claude Code discovery:

```markdown
## llm_runtime_hints

This project includes the `llm_runtime_hints` gem for runtime performance analysis.

### When to use
- User asks about performance of an endpoint
- User wants to optimize slow requests
- Investigating N+1 queries or bottlenecks

### How to use (Local Rails Development)

**Option A: File-based toggle (recommended)**
```bash
# Enable tracing (no restart needed)
touch tmp/llm_hints_enabled

# Make requests to the endpoint you want to analyze
curl http://localhost:3000/api/users

# Analyze the captured trace
bundle exec rake llm_hints:analyze_endpoint[/api/users]

# Disable tracing when done
rm tmp/llm_hints_enabled
```

**Option B: Per-request tracing via header**
```bash
curl -H "X-LLM-Trace: true" http://localhost:3000/api/users
bundle exec rake llm_hints:analyze_endpoint[/api/users]
```

### How to use (Production - Datadog)
1. Use the Datadog MCP to fetch traces for the endpoint
2. Pass the trace data to `LlmRuntimeHints::Adapters::DatadogAdapter.parse_and_analyze(data)`

### How to use (Production - Sentry)
1. Use the Sentry MCP to fetch performance data
2. Pass to `LlmRuntimeHints::Adapters::SentryAdapter.parse_and_analyze(data)`
```

## APM Adapters

### Datadog Adapter

For production trace analysis via Datadog MCP:

```ruby
# Fetch traces using Datadog MCP, then:
trace = LlmRuntimeHints::Adapters::DatadogAdapter.build_trace(datadog_spans)
analyzer = LlmRuntimeHints::Analyzer.new
puts analyzer.analyze(trace)
```

See `LlmRuntimeHints::Adapters::DatadogAdapter.mcp_instructions` for MCP tool call examples.

### Sentry Adapter

For production trace analysis via Sentry MCP:

```ruby
# Fetch traces using Sentry MCP, then:
trace = LlmRuntimeHints::Adapters::SentryAdapter.build_trace(sentry_data)
analyzer = LlmRuntimeHints::Analyzer.new
puts analyzer.analyze(trace)
```

See `LlmRuntimeHints::Adapters::SentryAdapter.mcp_instructions` for MCP tool call examples.

## How It Works

1. **Tracing**: When enabled, the Rack middleware wraps each request with a TracePoint that captures method calls in your application code.

2. **Span Collection**: Each method call becomes an OpenTelemetry-compatible span with:
   - Method name and class
   - Parameter names and values
   - Return value
   - Duration
   - File path and line number

3. **Storage**: Traces are stored in a thread-safe, in-memory store (recent 100 by default).

4. **Analysis**: The Analyzer sends the trace to an LLM (via ruby_llm) with a prompt designed to identify:
   - N+1 query patterns
   - Slow method calls (>10ms)
   - Unnecessary computations
   - Caching opportunities
   - Database optimization suggestions

## Performance Considerations

- **Development only**: The gem is designed for the development group. Middleware only loads when `Rails.env.development?`.
- **Explicit opt-in**: Even in development, tracing is disabled by default.
- **Filtered tracing**: By default, only `app/` code is traced, excluding framework and gem code.
- **Per-request option**: Use the `X-LLM-Trace: true` header to trace individual requests without global overhead.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests.

```bash
bin/setup
rake spec
bin/console  # Interactive prompt for experimentation
```

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/aantix/llm_runtime_hints.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
