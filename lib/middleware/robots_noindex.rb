# Tells search engines not to index any response. Installed only on Staging
# (config/environments/production.rb, ADR 0007), first in the middleware stack
# so it also covers files from public/, error pages and refused hosts.
class RobotsNoindex
  def initialize(app)
    @app = app
  end

  def call(env)
    status, headers, body = @app.call(env)
    headers["x-robots-tag"] = "noindex"
    [ status, headers, body ]
  end
end
