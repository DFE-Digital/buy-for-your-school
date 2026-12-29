module Engagement
  class ApplicationController < ::ApplicationController
    include SupportAgents

  private

    def portal_namespace = :engagement

    def authorize_agent_scope = :access_e_and_o_portal?

    def case_record_read_actions = SupportAgents::CASE_RECORD_READ_ACTIONS
  end
end
