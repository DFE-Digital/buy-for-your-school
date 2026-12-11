require_relative "boot"
require_relative "../lib/real_ip"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module BuyForYourSchool
  class Application < Rails::Application
    config.generators do |g|
      g.test_framework :rspec,
                       fixtures: true,
                       view_specs: false,
                       helper_specs: false,
                       routing_specs: false,
                       controller_specs: false,
                       request_specs: false
      g.fixture_replacement :factory_bot, dir: "spec/factories"
    end

    # Make sure the `form_with` helper generates local forms, instead of defaulting
    # to remote and unobtrusive XHR forms
    config.action_view.form_with_generates_remote_forms = false

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration can go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded after loading
    # the framework and any gems in your application.

    # Automatically add UUID as the type of primary key on new tables, if you
    # use the Rails migration generator with 'create'
    config.generators do |g|
      g.orm :active_record, primary_key_type: :uuid
    end

    config.active_job.queue_adapter = :sidekiq

    # Autoload lib directory for FABS files
    config.autoload_paths << Rails.root.join("lib")

    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.{rb,yml}")]
    config.i18n.default_locale = :en
    config.i18n.enforce_available_locales = false

    # Custom exception page handling
    config.exceptions_app = routes

    # Set London as the timezone - handles daylight savings automatically
    config.time_zone = "London"

    config.middleware.use RealIp

    # detect bots in order to keep user journey data clean
    config.middleware.use Rack::CrawlerDetect

    require "middleware/user_journey_tracking"
    config.middleware.use UserJourneyTracking, "/referrals", :govuk, step_description_source: ->(_request, route_params) { route_params[:referral_path] }
    config.middleware.use UserJourneyTracking, "/procurement-support", :ghbs_rfh
    config.middleware.use UserJourneyTracking, "/", :ghbs_specify, path_root_strict: true

    require "middleware/maintenance_mode"
    config.middleware.insert_before 0, MaintenanceMode

    require "middleware/no_index"
    config.middleware.insert_before 0, NoIndex

    config.active_support.cache_format_version = 7.1

    config.x.public_frontend_translation_namespaces = %w[
      breadcrumbs
      categories
      date
      offers
      results
      search
      service
      shared
      solutions
    ]

    # Enable locale substitution from Contentful
    config.x.public_frontend_contentful_enabled = true

    # Don't raise exceptions for undefined feature flags
    config.flipper.strict = false

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
