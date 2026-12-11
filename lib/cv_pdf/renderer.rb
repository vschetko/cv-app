require "ferrum"
require "puma"
require "puma/server"

class CvPdf
  class Renderer
    FONT = "Inter"
    FONT_WEIGHTS = [ 400, 600, 700 ].freeze
    FONT_SAMPLE = "Aął"
    LOAD_FONTS = FONT_WEIGHTS.map { |weight| %(document.fonts.load("#{weight} 12px #{FONT}", "#{FONT_SAMPLE}")) }.join(";")
    READY = <<~JS
      #{FONT_WEIGHTS.map { |weight| %(document.fonts.check("#{weight} 12px #{FONT}", "#{FONT_SAMPLE}")) }.join(" && ")} &&
        document.fonts.status === "loaded" &&
        document.querySelector("[data-email-target=address]")?.textContent.includes("@")
    JS
    VARIANT_PAGE = %(document.querySelector('meta[name="robots"][content~="noindex"]') !== null)
    PDF_OPTIONS = {
      prefer_css_page_size: true,
      print_background: false,
      display_header_footer: false,
      generate_tagged_pdf: true,
      generate_document_outline: true
    }.freeze

    def initialize(app: Rails.application, timeout: 30)
      @app = app
      @timeout = timeout
    end

    def render(directory, pages = CvPdf::PAGES)
      FileUtils.mkdir_p(directory)
      serve do |base_url|
        browse do |page|
          errors = pages.filter_map do |key, path|
            page.go_to(base_url + path)
            raise "#{key} answered #{page.network.status}" unless page.network.status == 200
            raise "#{key} isn't a Variant page" if key.start_with?("variants/") && !page.evaluate(VARIANT_PAGE)

            page.command("Emulation.setEmulatedMedia", media: "print")
            page.execute(LOAD_FONTS)
            wait_until_ready(page, key)
            file = File.join(directory, "#{key}.pdf")
            FileUtils.mkdir_p(File.dirname(file))
            page.pdf(path: file, **PDF_OPTIONS)
            yield key, page if block_given?
            FileUtils.touch(directory)
            nil
          rescue StandardError => error
            error
          end
          raise errors.first if errors.any?
        end
      end
    end

    private

    def serve
      host = ENV.fetch("APP_HOST", "shchetkov.dev")
      app = ->(env) { @app.call(env.merge("HTTP_HOST" => host, "HTTP_X_FORWARDED_PROTO" => "https", "cv_pdf.renderer" => true)) }
      server = Puma::Server.new(app, nil, min_threads: 1, max_threads: 4, log_writer: Puma::LogWriter.null)
      server.add_tcp_listener("127.0.0.1", 0)
      server.run
      yield "http://127.0.0.1:#{server.connected_ports.first}"
    ensure
      server&.stop(true)
    end

    def browse
      browser = Ferrum::Browser.new(timeout: @timeout, process_timeout: @timeout, browser_path: ENV["BROWSER_PATH"],
        browser_options: { "no-sandbox" => nil })
      yield browser.create_page
    ensure
      browser&.quit
    end

    def wait_until_ready(page, key)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + @timeout
      until page.evaluate(READY)
        raise "#{key} wasn't ready to print within #{@timeout}s" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

        sleep 0.1
      end
    end
  end
end
