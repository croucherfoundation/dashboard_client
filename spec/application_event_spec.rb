require_relative 'spec_helper'
require 'open3'

RSpec.describe DashboardClient::ApplicationEvent do
  let(:secret) { 'school-tour-source-test-secret' }
  let(:event) { {'id' => 634, 'participation_method' => 'application', 'sessions' => []} }
  let(:stubs) { Faraday::Adapter::Test::Stubs.new }

  around do |example|
    original = ENV['DASHBOARD_API_URL']
    ENV['DASHBOARD_API_URL'] = 'https://dashboard.example.test'
    example.run
  ensure
    original.nil? ? ENV.delete('DASHBOARD_API_URL') : ENV['DASHBOARD_API_URL'] = original
  end

  before do
    allow(Faraday).to receive(:new).and_wrap_original do |original, *args, **kwargs, &block|
      original.call(*args, **kwargs, &block).tap { |connection| connection.adapter :test, stubs }
    end
  end

  def fetch_event
    described_class.fetch(reference: {'id' => '634'}, actor_uid: 'staff', secret: secret)
  end

  it 'loads the client and its error hierarchy in a fresh Ruby process' do
    _, stderr, status = Open3.capture3(RbConfig.ruby, '-I', File.expand_path('../lib', __dir__),
      '-e', 'require "dashboard_client"; abort "Invalid error hierarchy" unless DashboardClient::ApplicationEvent::Unavailable < DashboardClient::Error')
    expect(status.success?).to be(true), stderr
  end

  it 'uses the configured backend, bounded timeouts and a scoped token that expires after 60 seconds' do
    stubs.get('/api/csw/application_event') do |env|
      expect(env.url.host).to eq('dashboard.example.test')
      expect(env.request.timeout).to eq(10)
      expect(env.request.open_timeout).to eq(3)
      expect(env.request_headers['Accept']).to eq('application/json')
      key = OpenSSL::HMAC.digest('SHA256', secret, 'school-tour-event-source-v1')
      verifier = ActiveSupport::MessageVerifier.new(key, digest: 'SHA256', serializer: JSON)
      token = env.request_headers.fetch('X-School-Tour-Source')
      expect(verifier.verified(token, purpose: 'school-tour-event-source')).
        to eq('actor_uid' => 'staff', 'reference' => {'id' => '634'})
      expect(verifier.verified(token, purpose: 'another-purpose')).to be_nil
      allow(Time).to receive(:now).and_return(Time.now + 61)
      expect(verifier.verified(token, purpose: 'school-tour-event-source')).to be_nil
      [200, {'Content-Type' => 'application/json'}, {data: event}.to_json]
    end
    expect(fetch_event).to eq(event)
    stubs.verify_stubbed_calls
  end

  it 'reports missing backend and shared authentication configuration without making a request' do
    ENV.delete('DASHBOARD_API_URL')
    expect { fetch_event }.to raise_error(described_class::Unavailable, 'DASHBOARD_API_URL is not configured')
    ENV['DASHBOARD_API_URL'] = 'https://dashboard.example.test'
    expect { described_class.fetch(reference: {'id' => '634'}, actor_uid: 'staff', secret: '') }.
      to raise_error(described_class::Unavailable, 'Shared authentication is not configured')
  end

  it 'reports rejected requests rather than returning an event' do
    stubs.get('/api/csw/application_event') { [403, {}, ''] }
    expect { fetch_event }.to raise_error(described_class::Unavailable, 'Dashboard event lookup returned HTTP 403')
  end

  it 'reports network failures as unavailable' do
    stubs.get('/api/csw/application_event') { raise Faraday::TimeoutError, 'request timed out' }
    expect { fetch_event }.to raise_error(described_class::Unavailable, /Faraday::TimeoutError/)
  end

  it 'rejects malformed JSON' do
    stubs.get('/api/csw/application_event') { [200, {'Content-Type' => 'application/json'}, '{'] }
    expect { fetch_event }.to raise_error(described_class::Unavailable, /Faraday::ParsingError/)
  end

  it 'rejects incomplete responses and non-application events' do
    [nil, [], {}, {'data' => event.merge('sessions' => nil)},
      {'data' => event.merge('participation_method' => 'booking')}].each do |body|
      stubs.get('/api/csw/application_event') { [200, {'Content-Type' => 'application/json'}, body.to_json] }
      expect { fetch_event }.to raise_error(described_class::Unavailable,
        'Dashboard did not return an application event and its sections')
    end
  end
end
