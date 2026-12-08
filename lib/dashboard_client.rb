require "dashboard_client/version"
require "rails/engine"
require "dashboard_client/engine"
require 'request_store'
require 'active_resource'

module DashboardClient
  class Error < StandardError; end
end

require "dashboard_client/application_event"
require "dashboard_client/school_tour_allocation"
