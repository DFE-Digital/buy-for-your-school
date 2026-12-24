# Management pages are view-only for users without admin settings access; agent management is gated separately by each controller.
module ManagementAccess
  extend ActiveSupport::Concern

  READ_ONLY_ACTIONS = %w[index show subgroups].freeze

private

  def management_write_scope = write_scope_for(:manage_admin_settings?)

  def write_scope_for(policy) = (policy unless READ_ONLY_ACTIONS.include?(action_name))
end
