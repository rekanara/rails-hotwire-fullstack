# Landing page: counts the role may see, the latest announcements and,
# with audit access, recent activity.
class DashboardController < ApplicationController
  def show
    @stats = {}
    @stats[:users] = User.kept.count if can?("users.manage")
    @stats[:active_users] = User.kept.where(is_active: true).where.not(password_hash: nil).count if can?("users.manage")
    @stats[:roles] = Role.count if can?("roles.manage")
    @stats[:unread] = current_user.notifications.unread.count
    @announcements = Announcement.published.feed.with_rich_text_content.limit(3) if can?("announcements.view")
    if can?("audit.view")
      all = Current.grants.any? { it[:resource] == "audit" && it[:action] == "view" && it[:scope] == "all" }
      @activity = AuditLog.filtered(all ? {} : { actor_id: Current.user_id }).includes(:actor).limit(8)
    end
  end
end
