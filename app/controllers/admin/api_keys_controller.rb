module Admin
  # Keys for server-to-server callers. The secret is shown once, right after
  # creation; only its digest is stored.
  class ApiKeysController < ApplicationController
    requires_permission "apiKeys.manage"
    before_action :set_key, only: %i[edit update destroy]

    def index
      @keys = ApiKey.order(created_at: :desc)
    end

    def new
      @key = ApiKey.new
    end

    def create
      @key = ApiKey.new(name: params.dig(:api_key, :name))
      return render(:new, status: :unprocessable_content) unless @key.valid?
      @key = ApiKey.generate!(@key.name)
      audit "api_key.create", "api_key", @key.id, after: snapshot
      render :created # the modal now shows the secret, once
    end

    def edit; end

    def update
      before = snapshot
      return render(:edit, status: :unprocessable_content) unless @key.update(params.expect(api_key: %i[name is_active]))
      audit "api_key.update", "api_key", @key.id, before:, after: snapshot
      saved admin_api_keys_path, t(".updated")
    end

    def destroy
      @key.destroy!
      audit "api_key.delete", "api_key", @key.id, before: snapshot
      redirect_to admin_api_keys_path, notice: t(".deleted"), status: :see_other
    end

    private

    def set_key = @key = ApiKey.find(params[:id])
    def snapshot = @key.slice(:name, :prefix, :is_active)
  end
end
