# frozen_string_literal: true

require "faraday"
require "json"
require "openssl"
require "securerandom"

require_relative "pdfsub/version"

# Official Ruby SDK for the PDFSub API.
#
# Quickstart:
#
#   require "pdfsub"
#   client = PDFSub::Client.new(api_key: ENV.fetch("PDFSUB_API_KEY"))
#   pdf = client.convert.pdf(source: { url: "https://example.com" })
#   File.binwrite("out.pdf", pdf)
#
# Docs: https://pdfsub.com/api/docs
module PDFSub
  DEFAULT_BASE_URL    = "https://pdfsub.com/api/v1".freeze
  DEFAULT_TIMEOUT     = 60
  DEFAULT_MAX_RETRIES = 3

  class Error < StandardError; end

  class HttpError < Error
    attr_reader :status, :code, :request_id, :retry_after_seconds, :body

    def initialize(message, status:, code:, request_id:, retry_after_seconds:, body:)
      super(message)
      @status = status
      @code = code
      @request_id = request_id
      @retry_after_seconds = retry_after_seconds
      @body = body
    end
  end

  # Constant-time verify a `X-PDFSub-Signature` header value against the
  # HMAC-SHA256 of body computed with secret.
  #
  #   PDFSub.verify_webhook(raw, request.headers["x-pdfsub-signature"], secret)
  def self.verify_webhook(body, signature, secret)
    presented = signature.start_with?("sha256=") ? signature.sub("sha256=", "") : signature
    computed  = OpenSSL::HMAC.hexdigest("sha256", secret, body)
    return false unless presented.bytesize == computed.bytesize

    OpenSSL.fixed_length_secure_compare(presented, computed)
  end

  class Client
    attr_reader :convert, :templates, :jobs, :webhook_secrets

    def initialize(api_key:, base_url: DEFAULT_BASE_URL, timeout: DEFAULT_TIMEOUT,
                   max_retries: DEFAULT_MAX_RETRIES, user_agent: nil, adapter: Faraday.default_adapter)
      raise Error, "api_key is required" if api_key.nil? || api_key.empty?

      @api_key     = api_key
      @base_url    = base_url.chomp("/")
      @max_retries = max_retries
      @user_agent  = user_agent || "pdfsub-ruby-sdk/#{VERSION}"
      @connection  = Faraday.new(@base_url, request: { timeout: timeout }) do |f|
        f.adapter adapter
      end

      @convert         = ConvertResource.new(self)
      @templates       = TemplatesResource.new(self)
      @jobs            = JobsResource.new(self)
      @webhook_secrets = WebhookSecretsResource.new(self)
    end

    # @api private
    def request(method, path, body: nil, binary: false, idempotency_key: nil)
      headers = {
        "Authorization" => "Bearer #{@api_key}",
        "User-Agent" => @user_agent,
        "Accept" => binary ? "*/*" : "application/json"
      }
      if method == :post
        headers["Idempotency-Key"] = idempotency_key || SecureRandom.uuid
      end
      headers["Content-Type"] = "application/json" if body

      attempt = 0
      loop do
        attempt += 1
        response = @connection.run_request(method, path, body && JSON.generate(body), headers)
        request_id = response.headers["x-request-id"]
        status = response.status

        return [nil, request_id] if status == 204
        if status.between?(200, 299)
          return [response.body, request_id] if binary

          parsed = response.body.empty? ? nil : JSON.parse(response.body)
          return [parsed, request_id]
        end

        transient = status >= 500 || status == 429
        if transient && attempt <= @max_retries
          sleep(backoff_seconds(attempt, response.headers["retry-after"]))
          next
        end

        raise_http_error(response)
      end
    rescue Faraday::Error => e
      raise Error, "request failed: #{e.message}"
    end

    private

    def backoff_seconds(attempt, retry_after)
      return [retry_after.to_f, 30.0].min if retry_after && retry_after.to_f.positive?

      base = [0.25 * (2**(attempt - 1)), 30.0].min
      jitter = base * (rand * 0.5 - 0.25)
      [0.0, base + jitter].max
    end

    def raise_http_error(response)
      parsed = response.body && !response.body.empty? ? safe_parse(response.body) : nil
      code = parsed && parsed.dig("error", "code") || "http_#{response.status}"
      message = parsed && parsed.dig("error", "message") || "PDFSub API returned #{response.status}"
      retry_after = response.headers["retry-after"]&.to_i
      retry_after = nil if retry_after&.zero?

      raise HttpError.new(
        message,
        status: response.status,
        code: code,
        request_id: response.headers["x-request-id"],
        retry_after_seconds: retry_after,
        body: parsed
      )
    end

    def safe_parse(s)
      JSON.parse(s)
    rescue JSON::ParserError
      nil
    end
  end

  class ConvertResource
    def initialize(client); @c = client; end

    def pdf(**params)
      body, = @c.request(:post, "/convert/pdf", body: params, binary: true)
      body
    end

    def image(**params)
      body, = @c.request(:post, "/convert/image", body: params, binary: true)
      body
    end

    def text(**params)
      body, = @c.request(:post, "/convert/text", body: params)
      body["text"]
    end

    def markdown(**params)
      body, = @c.request(:post, "/convert/markdown", body: params)
      body["markdown"]
    end
  end

  class TemplatesResource
    def initialize(client); @c = client; end

    def list
      body, = @c.request(:get, "/templates")
      body["templates"]
    end

    def create(**params)
      body, = @c.request(:post, "/templates", body: params)
      body
    end

    def get(id)
      body, = @c.request(:get, "/templates/#{id}")
      body
    end

    def update(id, **params)
      body, = @c.request(:put, "/templates/#{id}", body: params)
      body
    end

    def delete(id)
      @c.request(:delete, "/templates/#{id}")
      nil
    end
  end

  class JobsResource
    def initialize(client); @c = client; end

    def get(id)
      body, = @c.request(:get, "/jobs/#{id}")
      body
    end

    def wait(id, interval: 2.0, timeout: 600.0)
      deadline = Time.now + timeout
      loop do
        job = get(id)
        return job if %w[succeeded failed].include?(job["status"])
        raise Error, "job #{id} did not finish before timeout" if Time.now > deadline

        sleep(interval)
      end
    end
  end

  class WebhookSecretsResource
    def initialize(client); @c = client; end

    def list
      body, = @c.request(:get, "/webhooks/secrets")
      body["secrets"]
    end

    def create(**params)
      body, = @c.request(:post, "/webhooks/secrets", body: params)
      body
    end

    def delete(id)
      @c.request(:delete, "/webhooks/secrets/#{id}")
      nil
    end
  end
end
