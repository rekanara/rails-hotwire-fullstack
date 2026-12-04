# A domain error with an HTTP status and a stable machine code. Each feature
# declares its own as constants next to the code that raises them:
#
#   EmailTaken = AppError.define(:conflict, "EMAIL_TAKEN", "Email already in use")
#   raise EmailTaken
#   raise AppError::Validation, "email: is invalid"   # the argument becomes the detail
#
# The web shows `errors.codes.<CODE>` from the locale files (see
# ApplicationController); the JSON API answers the envelope.
class AppError < StandardError
  class << self
    attr_reader :status, :code, :default_message

    # Returns a subclass so every raise builds a fresh exception.
    def define(status, code, message)
      Class.new(self) do
        @status = Rack::Utils.status_code(status)
        @code = code
        @default_message = message
      end
    end
  end

  attr_reader :detail

  def initialize(detail = nil, message: nil)
    @detail = detail
    super(message || self.class.default_message)
  end

  def status = self.class.status
  def code = self.class.code

  # The user-facing text in the current locale.
  def translated = I18n.t("errors.codes.#{code}", default: message)

  Validation = define(:bad_request, "VALIDATION_ERROR", "Request validation failed")
  NotAuthenticated = define(:unauthorized, "NOT_AUTHENTICATED", "No authenticated user on request")
  Unauthorized = define(:unauthorized, "UNAUTHORIZED", "Unauthorized")
  NotFound = define(:not_found, "NOT_FOUND", "Not Found")
  RecordNotFound = define(:not_found, "NOT_FOUND", "Record not found")
  Conflict = define(:conflict, "CONFLICT", "Duplicate value")
  ReferenceConflict = define(:conflict, "CONFLICT", "Referenced record is in use or missing")
  PayloadTooLarge = define(:content_too_large, "REQUEST_ENTITY_TOO_LARGE", "Request Entity Too Large")
  TooManyRequests = define(:too_many_requests, "TOO_MANY_REQUESTS", "Too Many Requests")
  Internal = define(:internal_server_error, "INTERNAL_SERVER_ERROR", "Internal Server Error")
  NotReady = define(:service_unavailable, "NOT_READY", "Dependencies unavailable")
end
