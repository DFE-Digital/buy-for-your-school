module Engagement
  class ApplicationController < ::ApplicationController
    include SupportAgents

  private

    def portal_namespace = :engagement

    def authorize_agent_scope = :access_e_and_o_portal?

    def case_record_write_action? = (SupportAgents::CASE_RECORD_WRITE_ACTIONS + %w[upload remove]).include?(action_name)
  end
end
