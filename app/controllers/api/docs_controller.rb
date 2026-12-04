module Api
  # The OpenAPI contract (config/openapi/openapi.json) and Swagger UI.
  # Routed only outside production.
  class DocsController < ActionController::API
    SPEC_PATH = Rails.root.join("config/openapi/openapi.json")
    SWAGGER = "https://unpkg.com/swagger-ui-dist@5.17.14"

    def json = render(body: spec, content_type: "application/json; charset=utf-8")
    def yaml = render(body: YAML.dump(JSON.parse(spec)), content_type: "application/yaml; charset=utf-8")

    def ui
      # Its own policy: the app's CSP would block the Swagger bundle.
      response.headers["Content-Security-Policy"] = "default-src 'self'; script-src 'self' 'unsafe-inline' #{SWAGGER}; " \
                                                    "style-src 'self' #{SWAGGER}; img-src 'self' data:"
      render html: <<~HTML.html_safe
        <!doctype html><html><head><meta charset="utf-8"/><title>Rails Hotwire Fullstack API</title>
        <link rel="stylesheet" href="#{SWAGGER}/swagger-ui.css"/></head>
        <body><div id="swagger-ui"></div>
        <script src="#{SWAGGER}/swagger-ui-bundle.js"></script>
        <script>SwaggerUIBundle({ url: "/api/docs-json", dom_id: "#swagger-ui" })</script></body></html>
      HTML
    end

    private

    def spec = @spec ||= File.read(SPEC_PATH)
  end
end
