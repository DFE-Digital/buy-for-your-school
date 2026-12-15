require "csv"
require "wicked_pdf"

module Mis
  class JourneysController < ApplicationController
    skip_before_action :authenticate_user!, only: %i[start before_you_start]
    before_action :check_capability_one, only: %i[
      start
      start_procurement
      before_you_start
      create_procurement
      review
      calculate_quotes
      quotes
      quote_details
      quote_downloads
      download_quotes
    ]
    before_action :load_procurement, only: %i[
      review
      calculate_quotes
      quotes
      quote_details
      quote_downloads
      download_quotes
    ]
    before_action :require_quotes, only: %i[quote_details quote_downloads download_quotes]

    def start
      remember_mis_referrer
    end

    def start_procurement
      redirect_to mis_before_you_start_path
    end

    def before_you_start
      remember_mis_referrer
    end

    def create_procurement
      @procurement = current_user.mis_procurements.create!
      redirect_to mis_requirements_path(@procurement)
    end

    def review
      redirect_to mis_requirements_path(procurement) unless procurement.requirements_complete?
    end

    def calculate_quotes
      return redirect_to mis_quotes_path(procurement) if procurement.award
      return redirect_to mis_requirements_path(procurement) unless procurement.requirements_complete?

      if procurement.valid?
        Mis::CalculateQuotes.new(procurement).call
        redirect_to mis_quotes_path(procurement)
      else
        redirect_to mis_requirements_path(procurement), alert: "Complete the requirements before calculating prototype quotes."
      end
    end

    def quotes
      return redirect_to mis_review_path(procurement) unless procurement.quoted_at?

      @quotes = procurement.quotes.order(:total)
    end

    def quote_details
      @quote = procurement.quotes.find(params[:quote_id])
    end

    def quote_downloads; end

    def download_quotes
      @quotes = procurement.quotes.order(:total)
      respond_to do |format|
        format.csv do
          data = CSV.generate do |csv|
            csv << ["Supplier name", "Annual cost", "Implementation fees", "Contract term (years)", "Total contract cost"]
            @quotes.each do |quote|
              csv << [quote.supplier, quote.breakdown.fetch("annual_estimate"), quote.breakdown.fetch("implementation_estimate"), quote.breakdown.fetch("contract_years"), quote.total]
            end
          end
          send_data data, filename: "mis-supplier-comparison.csv", type: "text/csv", disposition: "attachment"
        end
        format.pdf do
          html = render_to_string(template: "mis/journeys/quotes_pdf", layout: "pdf", formats: [:html])
          data = WickedPdf.new.pdf_from_string(html, encoding: "UTF-8", page_size: "A4")
          send_data data, filename: "mis-supplier-quotes.pdf", type: "application/pdf", disposition: "attachment"
        end
      end
    end

  private

    attr_reader :procurement

    def check_capability_one
      head :not_found if Rails.env.production? || !Flipper.enabled?(:mis_c1_procurement)
    end

    def load_procurement
      @procurement = current_user.mis_procurements.find(params[:id])
    end

    def require_quotes
      return if procurement.quoted_at?

      redirect_to mis_review_path(procurement)
    end

    def remember_mis_referrer
      session.delete(:energy_onboarding)
      session.delete(:energy_case_tasks_path)
      session.delete(:faf_referrer)
      session.delete(:email_evaluator_link)
      session.delete(:email_school_buyer_link)
      session.delete(:evaluator_signin_link)
      session.delete(:school_buyer_signin_link)
      session[:mis_procurement] = true
    end
  end
end
