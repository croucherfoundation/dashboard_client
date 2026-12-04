require 'faraday'
require 'json'
require 'openssl'
require 'active_support/message_verifier'
require 'active_support/core_ext/numeric/time'

module DashboardClient
  class ApplicationEvent
    Unavailable = Class.new(Error)
    PURPOSE = 'school-tour-event-source'.freeze

    def self.fetch(reference:, actor_uid:, secret:)
      api_url = ENV.fetch('DASHBOARD_API_URL') { raise Unavailable, 'DASHBOARD_API_URL is not configured' }
      raise Unavailable, 'Shared authentication is not configured' if secret.blank?

      key = OpenSSL::HMAC.digest('SHA256', secret, 'school-tour-event-source-v1')
      verifier = ActiveSupport::MessageVerifier.new(key, digest: 'SHA256', serializer: JSON)
      token = verifier.generate({'actor_uid' => actor_uid, 'reference' => reference},
        expires_in: 60.seconds, purpose: PURPOSE)
      connection = Faraday.new(url: api_url, request: {timeout: 10, open_timeout: 3}) do |builder|
        builder.response :json
        builder.adapter Faraday.default_adapter
      end
      response = connection.get('/api/csw/application_event') do |request|
        request.headers['Accept'] = 'application/json'
        request.headers['X-School-Tour-Source'] = token
      end
      raise Unavailable, "Dashboard event lookup returned HTTP #{response.status}" unless response.success?

      data = response.body['data'] if response.body.is_a?(Hash)
      unless data.is_a?(Hash) && data['id'].present? && data['participation_method'] == 'application' && data['sessions'].is_a?(Array)
        raise Unavailable, 'Dashboard did not return an application event and its sections'
      end
      data
    rescue Faraday::Error => error
      raise Unavailable, "Dashboard event lookup failed (#{error.class.name})"
    end
  end
end
