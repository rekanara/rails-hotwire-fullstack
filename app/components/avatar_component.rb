# A user's picture, or their initials on a tinted circle.
class AvatarComponent < ApplicationComponent
  SIZES = { sm: "size-8 text-xs", md: "size-10 text-sm", lg: "size-16 text-lg" }.freeze

  def initialize(user:, size: :sm)
    @user = user
    @size = SIZES.fetch(size)
  end

  def call
    classes = cx("inline-flex shrink-0 items-center justify-center overflow-hidden rounded-full bg-brand-100 font-semibold text-brand-800", @size)
    if @user.avatar.attached? && @user.avatar.blob.persisted?
      image_tag(url_for(@user.avatar), alt: "", class: cx(classes, "object-cover"))
    else
      tag.span(@user.initials, class: classes, "aria-hidden": "true")
    end
  end
end
