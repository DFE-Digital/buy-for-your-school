RSpec.describe "Analytics session handling", type: :request do
  let(:sent_events) { [] }
  let(:session_cookie) { Rails.application.config.session_options.fetch(:key) }
  let(:user) { create(:user) }
  let(:engagement_event) do
    { event: { type: "page_engagement", data: { page_path: "/cms", engaged_time_ms: 10_000 } } }
  end

  around do |example|
    ClimateControl.modify(ENABLE_DFE_ANALYTICS: "TRUE") { example.run }
  end

  before do
    allow(DfE::Analytics::SendEvents).to receive(:do) { |events| sent_events.concat(events) }
  end

  after do
    RedisSessions.redis.flushdb
    RedisSessionLookup.redis.flushdb
  end

  def tracked_event
    sent_events.map(&:as_json).find { |event| event["event_type"].to_s == "page_engagement" }
  end

  def sign_in
    user_exists_in_dfe_sign_in(user:)
    get sign_in_path
    get cms_signin_path
    sent_events.clear
  end

  def csrf_token
    Nokogiri::HTML(response.body).at_css('meta[name="csrf-token"]')["content"]
  end

  it "does not create a session cookie for a standalone event" do
    post events_path, params: engagement_event, as: :json

    expect(response).to have_http_status(:no_content)
    expect(response.cookies).not_to have_key(session_cookie)
    expect(tracked_event).to be_present
  end

  it "preserves the signed-in user with a valid CSRF token", :with_csrf_protection do
    sign_in
    post events_path, params: engagement_event, as: :json, headers: { "X-CSRF-Token" => csrf_token }

    expect(response).to have_http_status(:no_content)
    expect(response.cookies).not_to have_key(session_cookie)
    expect(tracked_event.fetch("user_id")).to eq(user.id)
    get cms_signin_path
    expect(request.session[:dfe_sign_in_uid]).to eq(user.dfe_sign_in_uid)
  end

  it "retains the inherited CSRF protection against accessing an authenticated identity", :with_csrf_protection do
    sign_in
    post events_path, params: engagement_event, as: :json, headers: { "X-CSRF-Token" => "invalid" }

    # Invalid CSRF token will invoke Rails null-session strategy
    expect(tracked_event.fetch("user_id")).to be_nil
    expect(response.cookies).not_to have_key(session_cookie)
    get cms_signin_path
    expect(request.session[:dfe_sign_in_uid]).to eq(user.dfe_sign_in_uid)
  end

  it "does not write a session cookie when rejecting an unsupported event" do
    get cms_signin_path
    post events_path, params: { event: { type: "unsupported", data: {} } }, as: :json

    expect(response).to have_http_status(:bad_request)
    expect(response.cookies).not_to have_key(session_cookie)
  end
end
