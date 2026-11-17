class Csw::Event < ActiveResource::Base
  include DashboardActiveResourceConfig
  self.site                   = ENV['DASHBOARD_API_URL']
  self.prefix                 = '/api/csw/admin/'
  self.element_name           = "event_pages"
  self.format                 = DashboardFormatApiResponse
  self.include_format_in_path = false

  class << self
    def contract_event(attributes)
      raise ArgumentError, "Attributes must include :contract_id" unless attributes[:contract_id]

      post(:contract_event, {event: attributes})
    rescue ActiveResource::ResourceNotFound => e
      Rails.logger.error("Contract event not found: #{e.message}")
      nil
    rescue ActiveResource::ServerError => e
      Rails.logger.error("Server error while creating contract event: #{e.message}")
      nil
    end

    def contract_events(event_ids)
      ids = Array(event_ids).map(&:to_s).uniq
      return [] if ids.empty?
      raise ArgumentError, "At most 100 event IDs may be requested" if ids.length > 100
      raise ArgumentError, "Event IDs must be positive integers" unless ids.all? { |id| id.match?(/\A[1-9]\d*\z/) }

      Array(get(:contract_events, ids: ids)).map do |event|
        attributes = event.with_indifferent_access
        %i[event_id title chinese_title description chinese_description slug year status].index_with do |attribute|
          attributes[attribute]
        end
      end
    rescue ActiveResource::ClientError, ActiveResource::ServerError,
           ActiveResource::ConnectionError, ActiveResource::TimeoutError => e
      Rails.logger.error("Dashboard event summaries unavailable: #{e.message}")
      []
    end
  end
end
