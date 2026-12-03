namespace :frameworks do
  desc "Preview sync-archived frameworks with future expiry dates; pass apply to restore them"
  task :unarchive_future_expiry, [:action] => :environment do |_task, args|
    action = args[:action]
    raise ArgumentError, "Action must be 'apply' when provided" if action.present? && action != "apply"

    frameworks = Frameworks::Framework
      .where(source: :faf_import, status: :archived, is_archived: true)
      .where.not(faf_archived_at: nil)
      .where("provider_end_date > ?", Date.current)

    count = frameworks.count
    puts "#{action == 'apply' ? 'Restoring' : 'Would restore'} #{count} framework(s) with future expiry dates."

    if action == "apply"
      Frameworks::Framework.transaction do
        frameworks.find_each do |framework|
          puts "Restoring #{framework.id}: #{framework.name} (expires #{framework.provider_end_date})"
          framework.update!(
            status: :dfe_approved,
            is_archived: false,
            faf_archived_at: nil,
          )
        end
      end
    else
      frameworks.find_each do |framework|
        puts "Would restore #{framework.id}: #{framework.name} (expires #{framework.provider_end_date})"
      end
    end
  end
end
