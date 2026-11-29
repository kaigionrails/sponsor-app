# frozen_string_literal: true

module Admin
  class InvoicesController < Admin::ApplicationController
    before_action :set_conference

    def index
      prepare_invoice_inputs
      invoice_csv = MoneyForwardInvoiceCsv.new(
        conference: @conference,
        sponsorships: @invoice_filter.sponsorships,
        invoice_date: @invoice_date,
        delivery_date: @delivery_date,
        starting_invoice_number: @starting_invoice_number,
      )

      respond_to do |format|
        format.html do
          @invoice_headers = invoice_csv.headers
          @invoice_rows = invoice_csv.rows
          @excluded_invoice_rows = invoice_csv.excluded_rows
        end
        format.csv { export_csv(invoice_csv) }
      end
    end

    private def prepare_invoice_inputs
      @invoice_date = params[:invoice_date].present? ? parse_date(params[:invoice_date].to_s) : Time.zone.today
      @delivery_date = parse_date(params[:delivery_date].to_s) if params[:delivery_date].present?
      @starting_invoice_number = [params[:starting_invoice_number].to_i, 1].max
      filter_params = invoice_filter_params
      @invoice_filter = InvoiceSponsorshipFilter.new(
        conference: @conference,
        filters: filter_params[:filters],
        locales: filter_params[:locales],
        plan_ids: filter_params[:plan_ids],
        customization_filter: filter_params[:customization_filter],
      )
    end

    private def parse_date(value)
      Date.parse(value)
    rescue Date::Error
      raise ActionController::BadRequest, 'Invalid invoice or delivery date.'
    end

    private def export_csv(invoice_csv)
      if @delivery_date.blank?
        redirect_to conference_invoices_path(@conference), alert: 'Delivery date is required.'
      elsif invoice_csv.exportable?
        send_data(invoice_csv.to_csv, filename: "#{@conference.name.underscore.gsub(" ", "_")}_invoices.csv")
      else
        redirect_to conference_invoices_path(@conference, request.query_parameters), alert: 'There are no invoices to export.'
      end
    end

    private def set_conference
      @conference = Conference.find_by!(slug: params[:conference_slug])
      check_staff_conference_authorization!(@conference)
    end

    private def invoice_filter_params
      params.permit(:filters, :customization_filter, locales: [], plan_ids: [])
    end
  end
end
