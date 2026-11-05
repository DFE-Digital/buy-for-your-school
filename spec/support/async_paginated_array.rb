# frozen_string_literal: true

module SpecSupport
  class AsyncPaginatedArray < Array
    def paginate(*args, **options)
      super(*args, **options).tap do |page|
        page.define_singleton_method(:load_async) { self }
      end
    end
  end
end
