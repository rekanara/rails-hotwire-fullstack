require "timeout"

# Dependency probes for the system status page and /api/v1/health/ready.
module SystemHealth
  STARTED_AT = Time.current

  module_function

  # { database:, queue:, cache:, cable: } each { status: "up"|"down", latencyMs: }
  def checks
    {
      database: probe { ActiveRecord::Base.connection.select_value("SELECT 1") },
      queue: probe { SolidQueue::Process.where(last_heartbeat_at: 5.minutes.ago..).exists? || raise("no worker heartbeat") },
      cache: probe { Rails.cache.write("health-check", 1, expires_in: 1.minute) || raise("cache write failed") },
      cable: probe { ActionCable.server.pubsub.broadcast("health-check", "{}") }
    }
  end

  def ready? = probe { ActiveRecord::Base.connection.select_value("SELECT 1") }[:status] == "up"

  def probe
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    Timeout.timeout(2) { yield }
    { status: "up", latencyMs: ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round }
  rescue StandardError, Timeout::Error
    { status: "down", latencyMs: nil }
  end

  def uptime_seconds = (Time.current - STARTED_AT).to_i

  # Job counts for the status page.
  def queue_stats
    {
      ready: SolidQueue::ReadyExecution.count, scheduled: SolidQueue::ScheduledExecution.count,
      failed: SolidQueue::FailedExecution.count, workers: SolidQueue::Process.where(last_heartbeat_at: 5.minutes.ago..).count
    }
  end

  def integrations
    app = Rails.configuration.app
    { storage: app.storage_service, push: PushClient.instance.present?, payment: app.payment?, mailer: app.mailer?, sentry: app.sentry_dsn.present? }
  end
end
