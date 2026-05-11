# PDFSub Ruby SDK

[![Gem Version](https://img.shields.io/gem/v/pdfsub.svg)](https://rubygems.org/gems/pdfsub)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Official Ruby SDK for the [PDFSub API](https://pdfsub.com/api). Faraday-backed.

## Install

```bash
gem install pdfsub
```

Or in your `Gemfile`:

```ruby
gem "pdfsub"
```

Requires Ruby 3.0+.

## Quickstart

```ruby
require "pdfsub"

client = PDFSub::Client.new(api_key: ENV.fetch("PDFSUB_API_KEY"))

pdf = client.convert.pdf(
  source: { url: "https://example.com" },
  format: "A4"
)

File.binwrite("example.pdf", pdf)
```

## Endpoints

```ruby
pdf  = client.convert.pdf(source: { url: "..." })
png  = client.convert.image(source: { url: "..." }, target_format: "png")
text = client.convert.text(source: { url: "..." })
md   = client.convert.markdown(source: { url: "..." })

# Templates
tpl = client.templates.create(
  name: "Invoice",
  body: "<h1>Invoice for {{ customer.name }}</h1>..."
)
pdf = client.convert.pdf(source: { template_id: tpl["id"], data: { customer: { name: "Acme Inc." } } })

# Async jobs
job = client.jobs.wait(job_id)
```

## Webhook signature verification

```ruby
unless PDFSub.verify_webhook(raw_body, request.headers["x-pdfsub-signature"], ENV["PDFSUB_WEBHOOK_SECRET"])
  halt 401, "invalid signature"
end
# ... handle verified payload
```

## Configuration

```ruby
client = PDFSub::Client.new(
  api_key:     ENV["PDFSUB_API_KEY"],
  base_url:    "https://pdfsub.com/api/v1",
  timeout:     60,
  max_retries: 3
)
```

## Errors

```ruby
begin
  client.convert.pdf(source: { url: "..." })
rescue PDFSub::HttpError => e
  puts [e.code, e.status, e.request_id, e.message].inspect
end
```

## Docs

- API reference: <https://pdfsub.com/api/docs>
- This SDK's reference page: <https://pdfsub.com/api/docs/sdks/ruby>
- Pricing: <https://pdfsub.com/pricing#api>

## License

Apache-2.0
