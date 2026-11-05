require "rails_helper"

RSpec.describe "Case pagination response", type: :request do
  let(:all_cases) { SpecSupport::AsyncPaginatedArray.new(build_list(:support_case, 20, agent: nil)) }
  let(:new_cases) { SpecSupport::AsyncPaginatedArray.new(build_list(:support_case, 20, agent: nil)) }
  let(:my_cases) { SpecSupport::AsyncPaginatedArray.new(build_list(:support_case, 12, agent: nil)) }
  let(:triage_cases) { SpecSupport::AsyncPaginatedArray.new([]) }
  let(:results) { [all_cases, new_cases, my_cases, triage_cases] }

  before do
    agent_is_signed_in

    results_to_return = results.dup
    allow(Support::Case::Filtering).to receive(:new).and_wrap_original do |original, **attributes|
      filtering = original.call(**attributes)
      allow(filtering).to receive(:results).and_return(results_to_return.shift)
      filtering
    end
    allow(Support::CasePresenter).to receive(:wrap_collection).and_return([])
  end

  it "paginates All, New, and My Cases independently" do
    get "/support/cases", params: { cases_page: 2, new_cases_page: 1, my_cases_page: 2 }

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)

    expect(document.at_css("#all-cases .pagination__results").text).to include("Showing 11 to 20 of 20 results")
    expect(document.at_css("#new-cases .pagination__results").text).to include("Showing 1 to 10 of 20 results")
    expect(document.at_css("#my-cases .pagination__results").text).to include("Showing 11 to 12 of 12 results")
  end
end
