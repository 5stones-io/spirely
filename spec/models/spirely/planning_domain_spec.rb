require "rails_helper"

RSpec.describe Spirely::PlanningDomain do
  let(:church) { create(:church, enabled_modules: ["planning"]) }

  it "stores colors as upper-case hex" do
    domain = described_class.create!(church: church, name: " Worship ", color: " #7c5cd6", position: 0)

    expect([domain.name, domain.color]).to eq(["Worship", "#7C5CD6"])
  end

  it "rejects colors that aren't six-digit hex" do
    %w[blue #FFF 7C5CD6].each do |color|
      expect(described_class.new(church: church, name: "Worship", color: color)).not_to be_valid
    end
  end
end
