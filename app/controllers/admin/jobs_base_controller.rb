module Admin
  # Base controller of the Mission Control Jobs dashboard (/admin/jobs):
  # signed in, with settings.manage (see config/application.rb).
  class JobsBaseController < ApplicationController
    requires_permission "settings.manage"
  end
end
