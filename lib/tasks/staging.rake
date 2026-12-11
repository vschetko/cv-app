namespace :staging do
  desc "Empty Staging's databases, import the Base CV and create the Owner's account again (Staging only)"
  task :reset do
    host = "staging.shchetkov.dev"
    abort "staging:reset runs only on Staging (APP_HOST=#{host}); here APP_HOST is #{ENV["APP_HOST"].inspect}." unless ENV["APP_HOST"] == host

    require "io/console"
    console = IO.console
    abort "staging:reset asks for a password: run it with --interactive." unless console

    ENV["DISABLE_DATABASE_ENVIRONMENT_CHECK"] = "1"
    %w[primary queue cache].each { |database| Rake::Task["db:schema:load:#{database}"].invoke }
    Rake::Task["environment"].invoke
    User.reset_column_information

    print "Owner's email address: "
    user = User.new(email_address: $stdin.gets.to_s.strip)
    loop do
      user.password = console.getpass("Password (at least 15 characters): ")
      break if user.save

      puts user.errors.full_messages
    end
    BaseCv::Import.call
    CvPdf.remove_deleted_variants
    CvPdf.refresh_later
    puts "Staging holds only the Base CV from db/seeds/cv.yml; #{user.email_address} can sign in at https://#{host}/admin."
  end
end
