require "rails_helper"

RSpec.describe Mis::JourneysController do
  let(:user) { create(:user, :one_supported_school) }
  let(:procurement) { create(:mis_procurement) }

  before do
    Flipper.enable(:mis_c1_procurement)
    Flipper.enable(:mis_c2_award)
  end

  describe "GET #review" do
    it "sends the user back to the requirements until every step is answered" do
      incomplete = create(:mis_procurement, completed_steps: %w[which_school])
      user_is_signed_in(user: incomplete.user)

      get :review, params: { id: incomplete.id }

      expect(response).to redirect_to(mis_requirements_path(incomplete))
    end
  end

  describe "GET #buying_route" do
    it "hides capability 2 when its feature flag is disabled" do
      Flipper.disable(:mis_c2_award)
      user_is_signed_in(user: procurement.user)
      procurement.update!(quoted_at: Time.current)

      get :buying_route, params: { id: procurement.id }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "quote details and downloads" do
    render_views

    before do
      user_is_signed_in(user: procurement.user)
      Mis::CalculateQuotes.new(procurement).call
    end

    it "lists supplier links and total costs in ascending price order" do
      get :quotes, params: { id: procurement.id }

      document = Nokogiri::HTML(response.body)
      rows = document.css("tbody tr")
      expect(rows.map { |row| row.at_css("a").text }).to eq(procurement.quotes.order(:total).pluck(:supplier))
      expect(rows.map { |row| row.at_css("a")["href"] }).to eq(procurement.quotes.order(:total).map { |quote| mis_quote_details_path(procurement, quote) })
      expect(rows.map { |row| row.css("td").last.text }).to eq(procurement.quotes.order(:total).map { |quote| "£#{ActiveSupport::NumberHelper.number_to_delimited(quote.total.to_i)}" })
    end

    it "does not allow opening a quote from another procurement" do
      other = create(:mis_procurement)
      quote = Mis::CalculateQuotes.new(other).call.first

      expect { get :quote_details, params: { id: procurement.id, quote_id: quote.id } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end

    it "does not allow downloading another user's procurement" do
      other = create(:mis_procurement)

      expect { get :download_quotes, params: { id: other.id, format: :csv } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end

    it "downloads spreadsheet data matching the saved quote breakdowns" do
      get :download_quotes, params: { id: procurement.id, format: :csv }

      expect(response.media_type).to eq("text/csv")
      expect(response.headers["Content-Disposition"]).to include('attachment; filename="mis-supplier-comparison.csv"')
      rows = CSV.parse(response.body, headers: true)
      expected = procurement.quotes.order(:total).map do |quote|
        [quote.supplier, quote.breakdown.fetch("annual_estimate").to_s, quote.breakdown.fetch("implementation_estimate").to_s, quote.breakdown.fetch("contract_years").to_s, quote.total.to_s]
      end
      expect(rows.map(&:fields)).to eq(expected)
    end

    it "downloads a PDF containing all saved supplier quotes" do
      get :download_quotes, params: { id: procurement.id, format: :pdf }

      expect(response.media_type).to eq("application/pdf")
      expect(response.headers["Content-Disposition"]).to include('attachment; filename="mis-supplier-quotes.pdf"')
      expect(response.body).to start_with("%PDF-")
    end

    %i[quote_details quote_downloads download_quotes].each do |action|
      it "protects #{action} with the capability one feature flag" do
        Flipper.disable(:mis_c1_procurement)

        get action, params: { id: procurement.id, quote_id: procurement.quotes.first.id }

        expect(response).to have_http_status(:not_found)
      end

      it "redirects #{action} to review before quotes have been calculated" do
        procurement.update!(quoted_at: nil)

        get action, params: { id: procurement.id, quote_id: procurement.quotes.first.id }

        expect(response).to redirect_to(mis_review_path(procurement))
      end
    end
  end

  describe "GET #start" do
    it "does not expose synthetic demo quotes in production" do
      allow(Rails.env).to receive(:production?).and_return(true)

      get :start

      expect(response).to have_http_status(:not_found)
    end
  end
end
