require "rails_helper"

RSpec.describe CleanupJob do
  it "runs the cleanup and is scheduled daily" do
    expect(Maintenance).to receive(:cleanup).and_call_original
    described_class.perform_now
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)
    expect(recurring.dig("production", "maintenance_cleanup", "class")).to eq("CleanupJob")
  end
end
