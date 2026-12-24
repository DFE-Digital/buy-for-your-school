namespace :tophat do
  namespace :rfh do
    desc "Create a CMS caseworker for DSI_EMAIL to test RFH sign-in routing (CORE-864)"
    task sign_in: :environment do
      abort("Only available in development") unless Rails.env.development?

      email = ENV.fetch("DSI_EMAIL") { abort("Set DSI_EMAIL to the DfE Sign-in email you will log in with") }.strip.downcase

      agent = Support::Agent.where("lower(email) = ?", email).first_or_initialize
      agent.assign_attributes(
        email:,
        first_name: "Tophat",
        last_name: "RFH sign-in",
        roles: %w[procops],
        archived: false,
      )
      agent.save!

      puts "CMS caseworker ready for #{email}."
      puts "Sign in at https://localhost:3000/procurement-support with this account to test the CMS-linked path."
      puts "Sign in at https://localhost:3000/procurement-support with a different DfE Sign-in account (no CMS agent) for the non-CMS path."
    end
  end
end
