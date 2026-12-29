class Frameworks::Management::ApplicationController < Frameworks::ApplicationController
  include ManagementAccess

private

  def authorize_agent_scope = [super, :access_admin_settings?].compact
end
