class CvPdf
  DIRECTORY = Rails.root.join("storage/cv")
  PAGES = { "en" => "/", "pl" => "/pl" }.freeze
  MAX_RENDER_TIME = 15.minutes

  def self.path(locale, variant = nil)
    name = PAGES.keys.find { it == locale.to_s } || raise(ArgumentError, "no CV PDF for #{locale}")
    DIRECTORY.join("#{key(name, variant)}.pdf")
  end

  def self.filename(name, locale)
    suffix = locale.to_s == I18n.default_locale.to_s ? "" : "-#{locale.to_s.upcase}"
    "#{name.parameterize(preserve_case: true)}-CV#{suffix}.pdf"
  end

  def self.render(renderer: Renderer.new, base_only: false)
    FileUtils.mkdir_p(DIRECTORY)
    remove_abandoned_renders
    started = Time.current
    record(started_at: started)
    pages = pages(base_only ? [] : Variant.order(:id))
    Dir.mktmpdir("render-", DIRECTORY) do |directory|
      begin
        renderer.render(directory, pages)
      rescue StandardError => error
        nil
      end
      return if superseded_since?(started)

      files = pages.keys.index_with { File.join(directory, "#{it}.pdf") }.select { |_, file| File.file?(file) }
      digests = metadata.fetch("digests", {}).merge(files.transform_values { Digest::SHA256.file(it).hexdigest.first(16) })
      files.each { |key, file| File.rename(file, DIRECTORY.join("#{key}.pdf").tap { it.dirname.mkpath }) }
      if error
        record(digests:)
      elsif base_only
        record(release:, rendered_at: Time.current, digests:)
      else
        record(release:, rendered_from: started, rendered_at: Time.current, digests:)
      end
      remove_deleted_variants unless base_only
      raise error if error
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

  def self.remove_deleted_variants
    ids = Variant.ids.map(&:to_s)
    DIRECTORY.glob("variants/*").each { |directory| FileUtils.rm_rf(directory) unless directory.basename.to_s.in?(ids) }
    digests = metadata["digests"] or return
    record(digests: digests.reject { |key, _| key.start_with?("variants/") && !key.split("/")[1].in?(ids) })
  end

  def self.rendered_since?(time)
    rendered_from.present? && time.present? && rendered_from > time
  end

  def self.current?
    state == :up_to_date && metadata["release"] == release && PAGES.keys.all? { path(it).file? }
  end

  def self.digest(locale, variant = nil)
    metadata.dig("digests", key(locale, variant)) if path(locale, variant).file?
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

  def self.key(locale, variant) = variant ? "variants/#{variant.id}/#{locale}" : locale.to_s

  def self.pages(variants)
    [ nil, *variants ].flat_map do |variant|
      PAGES.map { |locale, page| [ key(locale, variant), variant ? "#{page}?for=#{variant.link_param}" : page ] }
    end.to_h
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

  private_class_method :rendering?, :unfinished_since, :superseded_since?, :remove_abandoned_renders, :key, :pages,
    :rendered_from, :release, :metadata, :time, :record
end
