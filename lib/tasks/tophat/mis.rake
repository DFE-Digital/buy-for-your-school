namespace :tophat do
  namespace :mis do
    desc "Enable and seed the MIS prototype for local development"
    task seed: :environment do
      abort("Only available in development") unless Rails.env.development?

      Rake::Task["tophat:mis:create_mis_procurements"].invoke
    end

    desc "Enable the MIS prototype and create example procurements for each route"
    task create_mis_procurements: :environment do
      abort("Only available in development") unless Rails.env.development?

      Flipper.enable(:mis_c1_procurement)
      Flipper.enable(:mis_c2_award)

      procurements = Mis::SeedPrototypeProcurements.new.call
      first_procurement = procurements.first
      puts "Seeded MIS prototype data for #{first_procurement.user.email} at #{first_procurement.support_organisation.name}:"
      procurements.each do |procurement|
        path = Rails.application.routes.url_helpers.mis_quotes_path(procurement)
        puts "  #{procurement.prototype_seed_key}: #{path}"
        award_path = Rails.application.routes.url_helpers.mis_award_details_path(procurement)
        puts "    Capability 2 (start or resume): #{award_path}"
      end
    end
  end
end
