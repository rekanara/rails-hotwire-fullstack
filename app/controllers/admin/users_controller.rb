module Admin
  # User management: a filterable, sortable, paginated table (in a Turbo
  # Frame), bulk actions, soft delete / restore, CSV import with a preview,
  # and CSV / XLSX export of the current filter.
  class UsersController < ApplicationController
    EXPORT_LIMIT = 10_000
    EXPORT_HEADER = %w[email fullName role status emailVerifiedAt lastLoginAt createdAt].freeze
    STATUSES = %w[active inactive invited deleted].freeze
    BULK_ACTIONS = %w[activate deactivate delete restore].freeze

    requires_permission "users.manage"
    before_action :set_user, only: %i[show edit update destroy invite restore]

    def index
      @page, @per = page_params
      users = filtered
      @total = users.count
      @users = sorted(users).with_attached_avatar.limit(@per).offset((@page - 1) * @per)
      @roles = Role.order(:name)
    end

    def show
      @activity = AuditLog.filtered(user_id: @user.id).includes(:actor).limit(20) if can?("audit.view")
    end

    def new
      @user = User.new
      @roles = Role.order(:name)
    end

    # Without a password the user gets an invite email.
    def create
      attrs = params.expect(user: %i[email full_name role_id password locale])
      @user = User.create_by_admin!(email: attrs[:email].to_s, full_name: attrs[:full_name].to_s, role_id: attrs[:role_id],
                                    password: attrs[:password].presence, locale: attrs[:locale].presence || I18n.default_locale.to_s)
      audit "user.create", "user", @user.id, after: snapshot(@user)
      saved admin_user_path(@user), t(@user.invited? ? ".invited" : ".created")
    rescue ActiveRecord::RecordInvalid, AppError => e
      @user = e.respond_to?(:record) ? e.record : User.new(attrs.except(:password))
      @user.errors.add(:email, e.translated) if e.is_a?(User::EmailTaken)
      @user.errors.add(:role_id, e.translated) if e.is_a?(User::InvalidRole)
      @roles = Role.order(:name)
      render :new, status: :unprocessable_content
    end

    def edit
      @roles = Role.order(:name)
    end

    def update
      attrs = params.expect(user: %i[full_name role_id is_active])
      before = snapshot(@user)
      @user.administer!(Current.user_id, full_name: attrs[:full_name], role_id: attrs[:role_id].presence,
                        is_active: attrs.key?(:is_active) ? attrs[:is_active] == "1" : nil)
      audit "user.update", "user", @user.id, before:, after: snapshot(@user.reload)
      saved admin_user_path(@user), t(".updated")
    rescue ActiveRecord::RecordInvalid
      @roles = Role.order(:name)
      render :edit, status: :unprocessable_content
    end

    def destroy
      @user.soft_delete!(Current.user_id)
      audit "user.delete", "user", @user.id, after: snapshot(@user)
      redirect_to admin_users_path, notice: t(".deleted"), status: :see_other
    end

    def restore
      @user.restore!
      audit "user.restore", "user", @user.id, after: snapshot(@user)
      redirect_to admin_user_path(@user), notice: t(".restored"), status: :see_other
    end

    def invite
      @user.reinvite!
      audit "user.invite", "user", @user.id
      redirect_back_or_to admin_user_path(@user), notice: t(".sent"), status: :see_other
    end

    # Applies one action to the selected users; refusals (e.g. yourself) are
    # reported per user, the rest still go through.
    def bulk
      ids = Array(params[:ids]).grep(/\A\h{8}-(\h{4}-){3}\h{12}\z/).uniq.first(100)
      action = params[:bulk_action]
      raise AppError::Validation unless BULK_ACTIONS.include?(action) && ids.any?

      failed = []
      User.where(id: ids).find_each do |user|
        case action
        when "delete" then user.soft_delete!(Current.user_id)
        when "restore" then user.restore!
        else user.administer!(Current.user_id, is_active: action == "activate")
        end
      rescue AppError => e
        failed << "#{user.email}: #{e.translated}"
      end
      audit "user.bulk", "user", "", after: { action:, ids:, failed: failed.size }
      flash[:alert] = failed.join("\n") if failed.any?
      redirect_back_or_to admin_users_path, notice: t(".done", count: ids.size - failed.size), status: :see_other
    end

    def export
      rows = sorted(filtered).limit(EXPORT_LIMIT).map do |u|
        [ u.email, u.full_name, u.role.name, u.status_label, u.email_verified_at, u.last_login_at, u.created_at ]
      end
      table = [ EXPORT_HEADER, *rows ]
      audit "user.export", "user", "", after: { format: params[:format], rows: rows.size }
      stamp = Time.current.to_date.iso8601
      respond_to do |format|
        format.csv { send_data Spreadsheet.csv(table), filename: "users-#{stamp}.csv", type: "text/csv; charset=utf-8" }
        format.xlsx { send_data Spreadsheet.xlsx(table, sheet: "Users"), filename: "users-#{stamp}.xlsx" }
      end
    end

    def import_template
      send_data Spreadsheet.csv([ %w[email fullName role], [ "jane@example.com", "Jane Doe", Role.order(:name).first&.name || "Admin" ] ]),
        filename: "users-import-template.csv", type: "text/csv; charset=utf-8"
    end

    def new_import; end

    # Step 1: parse the upload and show every row with its problems.
    def preview_import
      file = params[:file]
      raise UserImport::Invalid unless file.respond_to?(:read) && file.size.between?(1, UserImport::MAX_BYTES)
      @csv = file.read.force_encoding("UTF-8")
      @rows = UserImport.parse(@csv).rows
    rescue UserImport::Invalid => e
      flash.now[:alert] = e.message.sub(UserImport::Invalid.default_message, e.translated)
      render :new_import, status: :unprocessable_content
    end

    # Step 2: re-parses and re-checks the same CSV (posted back), then
    # creates the valid rows in one transaction and invites them.
    def create_import
      csv = params[:csv].to_s
      raise UserImport::Invalid if csv.bytesize > UserImport::MAX_BYTES
      result = UserImport.parse(csv).import!
      audit "user.import", "user", "", after: result
      flash[:alert] = result[:errors].map { "#{t('.row', row: it[:row])}: #{it[:message]}" }.join("\n") if result[:errors].any?
      redirect_to admin_users_path, notice: t(".imported", count: result[:created]), status: :see_other
    end

    private

    def set_user
      @user = User.includes(:role).find(params[:id])
    end

    def snapshot(user) = user.slice(:id, :email, :full_name, :role_id, :is_active, :deleted_at)

    def filtered
      users = User.includes(:role)
      users = params[:status] == "deleted" ? users.trashed : users.kept
      users = users.where(role_id: params[:role_id]) if params[:role_id].present?
      case params[:status]
      when "active" then users = users.where(is_active: true).where.not(password_hash: nil)
      when "inactive" then users = users.where(is_active: false)
      when "invited" then users = users.where(password_hash: nil)
      end
      search = params[:q].to_s.strip.first(100)
      search.present? ? users.search(search) : users
    end

    def sorted(users)
      column = User::SORTABLE.fetch(params[:sort].to_s, :created_at)
      direction = params[:order] == "asc" ? :asc : :desc
      order = User.arel_table[column].public_send(direction)
      order = order.nulls_last if %i[full_name last_login_at].include?(column)
      users.order(order, id: direction)
    end
  end
end
