class CvPdf
  DIRECTORY = Rails.root.join("storage/cv")
  PAGES = { "en" => "/", "pl" => "/pl" }.freeze
  MAX_RENDER_TIME = 5.minutes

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
    remove_abandoned_renders
    started = Time.current
    record(started_at: started)
    Dir.mktmpdir("render-", DIRECTORY) do |directory|
      renderer.render(directory)
      return if superseded_since?(started)

      files = PAGES.keys.to_h { |locale| [ locale, File.join(directory, "#{locale}.pdf") ] }
      digests = files.transform_values { |file| Digest::SHA256.file(file).hexdigest.first(16) }
      files.each { |locale, file| File.rename(file, path(locale)) }
      record(release:, rendered_from: started, rendered_at: Time.current, digests:)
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

  def self.rendered_since?(time)
    rendered_from.present? && time.present? && rendered_from > time
  end

  def self.current?
    state == :up_to_date && metadata["release"] == release && PAGES.keys.all? { path(it).file? }
  end

  def self.digest(locale)
    metadata.dig("digests", locale.to_s) if path(locale).file?
  end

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

  def self.rendered_at = time("rendered_at")

  def self.failed_at
    [ time("failed_at"), (unfinished_since unless rendering?) ].compact.max
  end

  def self.rendering? = unfinished_since&.after?(MAX_RENDER_TIME.ago) || false

  def self.unfinished_since
    started_at = time("started_at")
    finished_at = [ rendered_at, time("failed_at") ].compact.max
    requested_file = DIRECTORY.join("requested")
    requested_at = requested_file.mtime.in_time_zone if requested_file.file?
    [
      (started_at if started_at && (finished_at.nil? || started_at > finished_at)),
      (requested_at if requested_at && (started_at.nil? || requested_at > started_at))
    ].compact.max
  end

  def self.superseded_since?(time)
    metadata["release"] != release && rendered_at.present? && rendered_at > time
  end

  def self.remove_abandoned_renders
    DIRECTORY.glob("render-*").each { |directory| FileUtils.rm_rf(directory) if directory.mtime < MAX_RENDER_TIME.ago }
  end

  def self.rendered_from = time("rendered_from")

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

  private_class_method :rendering?, :unfinished_since, :superseded_since?, :remove_abandoned_renders, :rendered_from,
    :release, :metadata, :time, :record
end
