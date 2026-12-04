# Daily maintenance, scheduled in config/recurring.yml. Safe to run twice:
# the advisory lock lets one worker in, deletes are idempotent.
class CleanupJob < ApplicationJob
  queue_as :default

  def perform
    result = Maintenance.cleanup
    Rails.logger.info("maintenance cleanup: #{result.to_json}")
  end
end
