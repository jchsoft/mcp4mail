# A provider setup guide on the public site. Each guide is a Markdown file under
# app/views/guides/content/<provider>.md with a YAML front-matter block, so a new
# provider is a new file and nothing else:
#
#   ---
#   title: Seznam.cz
#   provider: seznam
#   summary: Switch on IMAP in Seznam settings, then sign in with the full address.
#   imap_host: imap.seznam.cz
#   needs_app_password: false
#   order: 10
#   ---
#
# The provider key comes from the front-matter, not the file name, and lookups
# go through that list — a request parameter never becomes a path.
#
# A translation sits next to the English file as <provider>.<locale>.md (e.g.
# gmail.cs.md) and is picked for I18n.locale; without one the English file is
# shown. A translation carries only the text: title, summary and the body. The
# facts (provider, imap_host, needs_app_password, order) come from the English
# file alone, so they cannot drift between languages. A heading another page
# links to keeps an explicit id that is the same in every language.
class Guide
  CONTENT_DIR = Rails.root.join("app/views/guides/content")
  FRONT_MATTER = /\A---\s*\n(.*?)\n---\s*\n(.*)\z/m
  BASE_LOCALE = "en"
  TRANSLATED_KEYS = %w[title summary].freeze

  attr_reader :provider, :title, :summary, :imap_host, :order, :body

  def self.all
    Dir[CONTENT_DIR.join("*.md")].reject { |path| translation?(path) }.map { |path| from_file(path) }.sort_by { |guide| [ guide.order, guide.title ] }
  end

  def self.find(provider)
    all.find { |guide| guide.provider == provider.to_s } ||
      raise(ActiveRecord::RecordNotFound, "No guide for provider #{provider.inspect}")
  end

  def self.from_file(path, locale: I18n.locale)
    attributes, body = parse(path)
    translation = path.to_s.sub(/\.md\z/, ".#{locale}.md")
    if locale.to_s != BASE_LOCALE && File.exist?(translation)
      text, body = parse(translation)
      extra = text.keys - TRANSLATED_KEYS
      raise ArgumentError, "#{translation} may carry only #{TRANSLATED_KEYS.join(" and ")}, not #{extra.join(", ")}" if extra.any?
      attributes.merge!(text)
    end
    new(**attributes.symbolize_keys, body:)
  end

  def self.parse(path)
    match = FRONT_MATTER.match(File.read(path)) or raise ArgumentError, "#{path} has no front-matter"
    [ YAML.safe_load(match[1]), match[2] ]
  end

  def self.translation?(path)
    File.basename(path, ".md").include?(".")
  end

  def initialize(title:, provider:, body:, summary: nil, imap_host: nil, needs_app_password: false, order: 100)
    @title = title
    @provider = provider.to_s
    @summary = summary
    @imap_host = imap_host
    @needs_app_password = needs_app_password
    @order = order
    @body = body
  end

  def needs_app_password?
    @needs_app_password
  end

  def to_param
    provider
  end

  # The files are ours, checked into the repository, so raw HTML in them is
  # allowed; nothing a visitor sends reaches the renderer.
  def html
    self.class.renderer.render(body).html_safe
  end

  def self.renderer
    @renderer ||= Redcarpet::Markdown.new(
      Redcarpet::Render::HTML.new(with_toc_data: true),
      tables: true, fenced_code_blocks: true, autolink: true, no_intra_emphasis: true
    )
  end
end
