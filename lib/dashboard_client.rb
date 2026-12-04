require "dashboard_client/version"
require "rails/engine"
require "dashboard_client/engine"
require 'request_store'
require 'active_resource'
require "dashboard_client/application_event"

module DashboardClient
  class Error < StandardError; end
end
