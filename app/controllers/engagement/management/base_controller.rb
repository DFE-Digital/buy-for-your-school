module Engagement
  class Management::BaseController < ::Engagement::ApplicationController
    include ManagementAccess

  private

    def authorize_agent_scope = [:access_admin_settings?, management_write_scope].compact

    def case_record_write_action? = false
  end
end
