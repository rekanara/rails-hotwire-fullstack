require "rails_helper"

# Every preview example renders without error.
RSpec.describe "Component previews", type: :component do
  ViewComponent::Preview.all.each do |preview|
    preview.examples.each do |example|
      it "#{preview.preview_name}/#{example}" do
        render_preview(example, from: preview)
        expect(rendered_content).to be_present
      end
    end
  end
end
