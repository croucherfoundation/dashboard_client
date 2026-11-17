require_relative "../app/models/concerns/dashboard_active_resource_config"
require_relative "../app/models/concerns/dashboard_format_api_response"
require_relative "../app/models/csw/event"

RSpec.describe DashboardClient do
  it "has a version number" do
    expect(DashboardClient::VERSION).not_to be nil
  end

  describe Csw::Event do
    it "loads event display summaries in a single batch" do
      attributes = {
        event_id: "125", title: "Direct event", chinese_title: "直接活動",
        description: "Short summary", chinese_description: "活動簡介",
        slug: "direct-event", year: "2028", status: "unpublished"
      }
      decoded = DashboardFormatApiResponse.decode({ data: [{ attributes: attributes }] }.to_json)
      expect(described_class).to receive(:get).with(:contract_events, ids: ["125", "126"]).and_return(decoded)

      expect(described_class.contract_events(%w[125 126])).to eq([
        {
          event_id: "125", title: "Direct event", chinese_title: "直接活動",
          description: "Short summary", chinese_description: "活動簡介",
          slug: "direct-event", year: "2028", status: "unpublished"
        }
      ])
    end

    it "preserves missing optional display fields as nil" do
      decoded = DashboardFormatApiResponse.decode({ data: [{ attributes: { event_id: "125", title: "Direct event" } }] }.to_json)
      allow(described_class).to receive(:get).and_return(decoded)

      summary = described_class.contract_events(["125"]).first

      expect(summary[:event_id]).to eq("125")
      expect(summary[:title]).to eq("Direct event")
      expect(summary[:description]).to be_nil
    end

    it "does not call Dashboard for empty IDs and rejects batches over 100 IDs" do
      expect(described_class).not_to receive(:get)
      expect(described_class.contract_events([])).to eq([])
      expect { described_class.contract_events((1..101).map(&:to_s)) }.to raise_error(ArgumentError)
    end
  end
end
