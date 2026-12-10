class CvPdf
  DIRECTORY = Rails.root.join("storage/cv")
  PAGES = { "en" => "/", "pl" => "/pl" }.freeze

  def self.path(locale)
    name = PAGES.keys.find { it == locale.to_s } || raise(ArgumentError, "no CV PDF for #{locale}")
    DIRECTORY.join("#{name}.pdf")
  end

  def self.filename(name, locale)
    suffix = locale.to_s == I18n.default_locale.to_s ? "" : "-#{locale.to_s.upcase}"
    "#{name.parameterize(preserve_case: true)}-CV#{suffix}.pdf"
  end

  def self.render(renderer: Renderer.new)
    FileUtils.mkdir_p(DIRECTORY)
    record(started_at: Time.current)
    Dir.mktmpdir(nil, DIRECTORY) do |directory|
      renderer.render(directory)
      files = PAGES.keys.to_h { |locale| [ locale, File.join(directory, "#{locale}.pdf") ] }
      digests = files.transform_values { |file| Digest::SHA256.file(file).hexdigest.first(16) }
      files.each { |locale, file| File.rename(file, path(locale)) }
      record(release:, rendered_at: Time.current, digests:)
    end
  rescue StandardError
    record(failed_at: Time.current)
    raise
  end

  def self.refresh_later
    FileUtils.mkdir_p(DIRECTORY)
    FileUtils.touch(DIRECTORY.join("requested"))
    CvPdfJob.perform_later
  end

  def self.started_since?(time)
    started_at.present? && time.present? && started_at > time
  end

  def self.current?
    metadata["release"] == release && PAGES.keys.all? { path(it).file? }
  end

  def self.digest(locale) = metadata.dig("digests", locale.to_s)

  def self.state
    if rendering?
      :rendering
    elsif failed_at && (rendered_at.nil? || failed_at > rendered_at)
      :failed
    elsif rendered_at
      :up_to_date
    else
      :none
    end
  end

  def self.started_at = time("started_at")
  def self.rendered_at = time("rendered_at")
  def self.failed_at = time("failed_at")

  def self.rendering?
    requested = DIRECTORY.join("requested")
    return true if requested.file? && (started_at.nil? || requested.mtime > started_at)

    started_at.present? && [ rendered_at, failed_at ].compact.all? { started_at > it }
  end

  def self.release = ENV["KAMAL_VERSION"]

  def self.metadata
    file = DIRECTORY.join("render.json")
    file.file? ? JSON.parse(file.read) : {}
  end

  def self.time(key)
    metadata[key]&.then { Time.zone.iso8601(it) }
  end

  def self.record(**values)
    File.atomic_write(DIRECTORY.join("render.json"), DIRECTORY) do |file|
      file.write(JSON.generate(metadata.merge(values.stringify_keys.transform_values { it.is_a?(Time) ? it.iso8601(6) : it })))
    end
  end

  private_class_method :rendering?, :release, :metadata, :time, :record
end
