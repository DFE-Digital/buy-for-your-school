require "rack/mock"
require "rack/auth/basic"
require "rack/urlmap"
require_relative "../../../lib/middleware/no_index"

RSpec.describe NoIndex do
  subject(:request) { Rack::MockRequest.new(described_class.new(app)) }

  let(:app) { ->(_env) { [200, { "Content-Type" => "application/json" }, ['{"ok":true}']] } }
  let(:paths) do
    %w[
      /cms
      /cec
      /admin
      /api
      /support
      /evaluation
      /frameworks
      /my_procurements
      /engagement
      /tickets
      /sidekiq
      /flipper
      /exit_survey
      /all_cases_survey
      /customer_satisfaction_surveys
      /end_of_journey_surveys
      /usability_surveys
    ]
  end

  it "excludes every listed entry point from indexing", :aggregate_failures do
    paths.each do |path|
      expect(request.get(path)["X-Robots-Tag"]).to eq("noindex, nofollow"), path
    end
  end

  it "excludes trailing slashes and nested pages", :aggregate_failures do
    paths.each do |path|
      ["#{path}/", "#{path}/nested/page"].each do |nested_path|
        expect(request.get(nested_path)["X-Robots-Tag"]).to eq("noindex, nofollow"), nested_path
      end
    end
  end

  it "does not exclude similarly named paths", :aggregate_failures do
    paths.each do |path|
      expect(request.get("#{path}_public")["X-Robots-Tag"]).to be_nil, path
    end
  end

  it "leaves public pages and query parameters unaffected", :aggregate_failures do
    ["/", "/solutions", "/procurement-support", "/public/cms", "/?next=/cms"].each do |path|
      expect(request.get(path)["X-Robots-Tag"]).to be_nil, path
    end
  end

  it "excludes journey steps, saved requests, and confirmations", :aggregate_failures do
    %w[
      /procurement-support/sign_in
      /procurement-support/categories/energy
      /procurement-support/request-id
      /procurement-support/request-id/name/edit
      /procurement-support-submissions/request-id
      /energy/which-school-buying-for
      /energy/which-mat-schools-buying-for/trust-id
      /energy/authorisation/case-id/school
      /energy/task-list/case-id
      /energy/vat-rate/case-id/org-id
      /energy/electricity-meter/case-id/org-id/meter-id
      /energy/check-answers/case-id
      /energy/information-submitted/case-id
      /energy/register-your-interest
      /energy/register-your-interest/confirmation
    ].each do |path|
      expect(request.get(path)["X-Robots-Tag"]).to eq("noindex, nofollow"), path
    end
  end

  it "keeps journey entry pages and public energy guidance indexable", :aggregate_failures do
    %w[
      /procurement-support
      /energy/before-you-start
      /energy/start
      /energy/guidance
      /energy/onboarding/guidance
    ].each do |path|
      [path, "#{path}/", "#{path}?referrer=campaign"].each do |public_path|
        expect(request.get(public_path)["X-Robots-Tag"]).to be_nil, public_path
      end
    end
  end

  it "does not extend journey exclusions to similarly named paths", :aggregate_failures do
    %w[/procurement-support-public /procurement-support-submissions-public /energy-public].each do |path|
      expect(request.get(path)["X-Robots-Tag"]).to be_nil, path
    end
  end

  it "does not exempt paths nested beneath a public entry page", :aggregate_failures do
    %w[/energy/before-you-start/step /energy/guidance/step /procurement-support/start].each do |path|
      expect(request.get(path)["X-Robots-Tag"]).to eq("noindex, nofollow"), path
    end
  end

  it "preserves JSON responses", :aggregate_failures do
    response = request.get("/api/solutions?query=test")

    expect(response["X-Robots-Tag"]).to eq("noindex, nofollow")
    expect(response.status).to eq(200)
    expect(response["Content-Type"]).to eq("application/json")
    expect(response.body).to eq('{"ok":true}')
  end

  context "when the application redirects" do
    let(:app) { ->(_env) { [302, { "Location" => "/cms/sign-in" }, []] } }

    it "adds the header without changing the redirect", :aggregate_failures do
      response = request.get("/cms")

      expect(response["X-Robots-Tag"]).to eq("noindex, nofollow")
      expect(response.status).to eq(302)
      expect(response["Location"]).to eq("/cms/sign-in")
    end
  end

  context "when the application uses Basic authentication" do
    let(:app) do
      authenticated_app = Rack::Auth::Basic.new(super()) { |username, password| username == "user" && password == "password" }
      Rack::URLMap.new("/sidekiq" => authenticated_app, "/flipper" => authenticated_app)
    end

    it "adds the header to authentication challenges", :aggregate_failures do
      %w[/sidekiq /flipper].each do |path|
        response = request.get(path)

        expect(response["X-Robots-Tag"]).to eq("noindex, nofollow")
        expect(response.status).to eq(401)
        expect(response["WWW-Authenticate"]).to start_with("Basic")
      end
    end

    it "adds the header to authenticated responses", :aggregate_failures do
      %w[/sidekiq /flipper].each do |path|
        response = request.get(path, "HTTP_AUTHORIZATION" => "Basic #{['user:password'].pack('m0')}")

        expect(response["X-Robots-Tag"]).to eq("noindex, nofollow")
        expect(response.status).to eq(200)
        expect(response.body).to eq('{"ok":true}')
      end
    end
  end
end
