threads_count = ENV.fetch("RAILS_MAX_THREADS", 3)
threads threads_count, threads_count
port ENV.fetch("PORT", 3020)
plugin :tmp_restart
# Production runs jobs in their own container (config/deploy.yml, `bin/jobs`).
# Set SOLID_QUEUE_IN_PUMA=true to run them inside Puma instead (single box, dev).
plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"] == "true"
pidfile ENV["PIDFILE"] if ENV["PIDFILE"]
