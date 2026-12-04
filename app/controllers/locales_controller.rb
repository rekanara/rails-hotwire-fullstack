# Language switch: saved on the user when signed in, else in a cookie.
class LocalesController < ApplicationController
  allow_unauthenticated_access

  def update
    locale = params[:locale].to_s
    return head(:bad_request) unless User::LOCALES.include?(locale)
    cookies.permanent[:locale] = { value: locale, same_site: :lax }
    current_user.update!(locale:) if authenticated?
    redirect_back_or_to root_path, status: :see_other
  end
end
