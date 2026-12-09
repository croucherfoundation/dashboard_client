require 'faraday'
require 'json'
require 'openssl'
require 'active_support/message_verifier'
require 'active_support/core_ext/numeric/time'

module DashboardClient
  # Signed commands that allocate (or release) group seats for a school-confirmed school-tour visit.
  class SchoolTourAllocation
    Unavailable = Class.new(Error)
    Rejected = Class.new(Error) do
      attr_reader :code

      def initialize(message = nil, code = nil)
        @code = code
        super(message)
      end
    end

    PURPOSE = 'school-tour-allocation'.freeze
    PATH = '/api/csw/school_tour_allocation'.freeze

    def self.allocate(application_id:, actor_uid:, secret:, **details)
      send_command(:post, 'allocate', application_id, actor_uid, secret, details)
    end

    def self.release(application_id:, actor_uid:, secret:)
      send_command(:delete, 'release', application_id, actor_uid, secret, {})
    end

    def self.status(application_id:, actor_uid:, secret:)
      send_command(:get, 'status', application_id, actor_uid, secret, {})
    end

    def self.send_command(verb, action, application_id, actor_uid, secret, details)
      api_url = ENV.fetch('DASHBOARD_API_URL') { raise Unavailable, 'DASHBOARD_API_URL is not configured' }
      raise Unavailable, 'Shared authentication is not configured' if secret.blank?

      key = OpenSSL::HMAC.digest('SHA256', secret, 'school-tour-allocation-v1')
      payload = details.transform_keys(&:to_s).merge('action' => action, 'application_id' => application_id, 'actor_uid' => actor_uid)
      token = ActiveSupport::MessageVerifier.new(key, digest: 'SHA256', serializer: JSON)
        .generate(payload, expires_in: 60.seconds, purpose: PURPOSE)
      connection = Faraday.new(url: api_url, request: {timeout: 15, open_timeout: 3}) do |builder|
        builder.response :json
        builder.adapter Faraday.default_adapter
      end
      response = connection.public_send(verb, PATH) do |request|
        request.headers['Accept'] = 'application/json'
        request.headers['X-School-Tour-Allocation'] = token
      end
      body = response.body.is_a?(Hash) ? response.body : {}
      return body['data'] if response.success? && body['data'].is_a?(Hash)
      raise Rejected.new(body['error'].presence || 'Dashboard refused the request.', body['code']) if response.status == 409

      raise Unavailable, "Dashboard allocation returned HTTP #{response.status}"
    rescue Faraday::Error => error
      raise Unavailable, "Dashboard allocation failed (#{error.class.name})"
    end
    private_class_method :send_command
  end
end
