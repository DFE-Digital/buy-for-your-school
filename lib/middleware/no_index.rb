class NoIndex
  PATH_PREFIXES = %w[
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
    /procurement-support
    /procurement-support-submissions
    /energy
  ].freeze

  PUBLIC_PATHS = %w[
    /procurement-support
    /energy/start
    /energy/guidance
    /energy/before-you-start
    /energy/onboarding/guidance
  ].freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    path = env["PATH_INFO"].delete_suffix("/")
    status, headers, body = @app.call(env)

    if !PUBLIC_PATHS.include?(path) && PATH_PREFIXES.any? { |prefix| path == prefix || path.start_with?("#{prefix}/") }
      headers = headers.merge("x-robots-tag" => "noindex, nofollow")
    end

    [status, headers, body]
  end
end
