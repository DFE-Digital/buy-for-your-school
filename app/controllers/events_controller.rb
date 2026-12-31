class EventsController < ApplicationController
  skip_before_action :authenticate_user!, :track_button_click
  prepend_before_action :verify_authenticity_token
  prepend_around_action :without_session_persistence

  EVENT_ALLOWLIST = {
    external_link_clicked: %i[text href],
    internal_link_clicked: %i[text href],
    page_engagement: %i[engaged_time_ms page_path page_title session_duration_ms timestamp],
  }.freeze

  def create
    type = event_params[:type]&.to_sym
    return bad_request unless EVENT_ALLOWLIST.key?(type)

    data = event_params[:data].to_h.slice(*EVENT_ALLOWLIST[type])
    send_dfe_analytics_event(type, data)

    head :no_content
  end

private

  def without_session_persistence
    yield
  ensure
    # Prevent analytics request from modifying session state
    request.session_options[:skip] = true
  end

  def event_params
    params.require(:event).permit(:type, data: {})
  end

  def bad_request
    head(:bad_request)
  end

  def send_dfe_analytics_event(type, data)
    event = DfE::Analytics::Event.new
      .with_type(type)
      .with_request_details(request)
      .with_response_details(response)
      .with_data(data:)

    with_feature_flag_context(event)

    DfE::Analytics::SendEvents.do([event])
  end
end
