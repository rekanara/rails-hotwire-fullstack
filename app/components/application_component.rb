# Base for every UI component (app/components). Components render with the
# app's helpers (t, link_to, url helpers); previews live in
# spec/components/previews (/rails/view_components in development).
class ApplicationComponent < ViewComponent::Base
  include Turbo::FramesHelper
  # Joins class lists, dropping blanks.
  def cx(*classes) = classes.flatten.compact_blank.join(" ")
end
