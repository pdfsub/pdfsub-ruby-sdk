require_relative "lib/pdfsub/version"

Gem::Specification.new do |s|
  s.name        = "pdfsub"
  s.version     = PDFSub::VERSION
  s.summary     = "Official Ruby SDK for the PDFSub API"
  s.description = "Convert HTML to PDF, image, plain text, or Markdown via the PDFSub API. Includes templates, async jobs, and webhook delivery."
  s.authors     = ["PDFSub"]
  s.homepage    = "https://pdfsub.com/api/docs/sdks/ruby"
  s.license     = "Apache-2.0"

  s.metadata = {
    "homepage_uri"      => "https://pdfsub.com/api",
    "source_code_uri"   => "https://github.com/pdfsub/pdfsub-ruby-sdk",
    "documentation_uri" => "https://pdfsub.com/api/docs/sdks/ruby",
    "bug_tracker_uri"   => "https://github.com/pdfsub/pdfsub-ruby-sdk/issues",
    "changelog_uri"     => "https://github.com/pdfsub/pdfsub-ruby-sdk/releases",
  }

  s.required_ruby_version = ">= 3.0"
  s.files = Dir.glob(%w[lib/**/* README.md LICENSE])
  s.require_paths = ["lib"]

  s.add_dependency "faraday", "~> 2.7"
  s.add_dependency "faraday-net_http", "~> 3.0"

  s.add_development_dependency "rspec", "~> 3.12"
  s.add_development_dependency "rubocop", "~> 1.60"
end
