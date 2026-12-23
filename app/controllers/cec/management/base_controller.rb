module Cec
  class Management::BaseController < ::Cec::ApplicationController
    include ManagementAccess

  private

    def authorize_agent_scope = [:access_admin_settings?, management_write_scope].compact
  end
end
