module Admin
  # Base controller of the Mission Control Jobs dashboard (/admin/jobs):
  # signed in, with settings.manage (see config/application.rb). The engine
  # brings its own helpers, so a refusal goes back to the app instead of
  # rendering the app's error page here.
  class JobsBaseController < ApplicationController
    requires_permission "settings.manage"

    private

    def render_app_error(error)
      redirect_to main_app.root_path, alert: error.translated
    end
  end
end
