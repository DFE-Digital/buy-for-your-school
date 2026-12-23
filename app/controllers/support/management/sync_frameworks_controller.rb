module Support
  module Management
    class SyncFrameworksController < BaseController
      after_action -> { flash.discard }, only: :create

      def index; end

      def create
        Support::SyncFrameworksJob.perform_later
        flash[:notice] = "Task triggered"
        render :index
      end

    private

      def authorize_agent_scope = [super, :access_admin_settings?]
    end
  end
end
