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

  desc "Preview merging duplicate framework providers into the oldest record; pass apply to merge them"
  task :merge_duplicate_providers, [:action] => :environment do |_task, args|
    action = args[:action]
    raise ArgumentError, "Action must be 'apply' when provided" if action.present? && action != "apply"

    duplicate_groups = Frameworks::Provider.all.group_by { |provider|
      provider.short_name.present? ? "short:#{provider.short_name.strip.downcase}" : "name:#{provider.name.to_s.strip.downcase}"
    }.select { |key, providers| providers.size > 1 && !key.end_with?(":") }

    duplicate_groups.each_value do |providers|
      keeper, *duplicates = providers.sort_by(&:created_at)

      duplicates.each do |duplicate|
        frameworks = Frameworks::Framework.where(provider_id: duplicate.id)
        puts "#{action == 'apply' ? 'Merging' : 'Would merge'} provider #{duplicate.id} (#{duplicate.name.inspect}, #{duplicate.short_name.inspect}) into #{keeper.id}, moving #{frameworks.count} framework(s)"
        next unless action == "apply"

        Frameworks::Provider.transaction do
          frameworks.find_each { |framework| framework.update!(provider_id: keeper.id) }
          duplicate.activity_log_items.update_all(subject_id: keeper.id)
          duplicate.destroy!
        end
      end
    end
  end
end
