# Fails a full run when a web route was never requested by a spec, so new
# pages arrive with tests. Skipped when only some files run. (The JSON API
# has its own guard in spec/api/support.)
module RouteCoverage
  HIT = Set.new
  # Framework routes (Active Storage, Action Text, Turbo, the jobs engine).
  IGNORED = %r{\A(active_storage|action_text|rails/|turbo/|action_mailbox|mission_control|view_components|api/)}

  def self.expected
    Rails.application.routes.routes.filter_map do |route|
      controller, action = route.defaults.values_at(:controller, :action)
      "#{controller}##{action}" if controller && action && !controller.match?(IGNORED)
    end.to_set
  end
end

ActiveSupport::Notifications.subscribe("process_action.action_controller") do |*, payload|
  RouteCoverage::HIT << "#{payload[:controller].underscore.delete_suffix('_controller')}##{payload[:action]}"
end

RSpec.configure do |config|
  config.after(:suite) do
    all_files = Dir[Rails.root.join("spec/**/*_spec.rb")].size
    next unless RSpec.configuration.files_to_run.size == all_files && RSpec.world.filtered_examples.values.flatten.size == RSpec.world.example_count

    missing = RouteCoverage.expected - RouteCoverage::HIT
    raise "Web routes without a spec: #{missing.sort.join(', ')}" if missing.any?
  end
end
