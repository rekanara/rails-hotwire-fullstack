# The inbox. New rows arrive live (Notification#broadcast_created).
class NotificationsController < ApplicationController
  def index
    @page, @per = page_params
    @unread_only = params[:filter] == "unread"
    inbox = current_user.notifications
    inbox = inbox.unread if @unread_only
    @total = inbox.count
    @notifications = inbox.newest_first.limit(@per).offset((@page - 1) * @per)
  end

  def read
    notification = current_user.notifications.find(params[:id])
    notification.mark_read!
    Notification.broadcast_badge(current_user)
    redirect_back_or_to notifications_path, status: :see_other
  end

  def read_all
    Notification.mark_all_read!(current_user)
    redirect_back_or_to notifications_path, notice: t(".done"), status: :see_other
  end
end
