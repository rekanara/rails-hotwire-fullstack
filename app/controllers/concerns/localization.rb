# Picks the UI language: the signed-in user's choice, else the `locale`
# cookie (set by the switcher on public pages), else Accept-Language, else
# the default (Indonesian).
module Localization
  extend ActiveSupport::Concern

  included do
    around_action :switch_locale
  end

  private

  def switch_locale(&)
    I18n.with_locale(requested_locale, &)
  end

  def requested_locale
    candidates = [ (current_user&.locale if authenticated?), cookies[:locale],
                   *request.headers["Accept-Language"].to_s.scan(/\b([a-z]{2})(?:-[A-Za-z]{2})?\b/).flatten ]
    candidates.compact.map(&:to_sym).find { I18n.available_locales.include?(it) } || I18n.default_locale
  end
end
