# A white panel with an optional header (title, description, actions).
class CardComponent < ApplicationComponent
  renders_one :actions

  def initialize(title: nil, description: nil, padded: true, **options)
    @title = title
    @description = description
    @padded = padded
    @options = options
  end
end
