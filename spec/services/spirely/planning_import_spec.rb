require "rails_helper"

RSpec.describe Spirely::PlanningImport do
  let(:church) { create(:church, enabled_modules: ["planning"]) }

  let(:plan) do
    {
      "domains" => [
        { "name" => "Worship", "color" => "#7C5CD6", "ministries" => ["Sunday Services", "Prayer"] },
        { "name" => "Outreach", "color" => "#2F7DE1", "ministries" => ["Missions"] },
      ],
    }
  end

  it "loads domains and ministries into the draft, in order" do
    described_class.new(church).call(plan)

    domains = church.planning_domains.active.ordered
    expect(domains.map { |d| [d.name, d.color, d.position] })
      .to eq([["Worship", "#7C5CD6", 0], ["Outreach", "#2F7DE1", 1]])
    expect(domains.first.ministries.active.ordered.map { |m| [m.name, m.position] })
      .to eq([["Sunday Services", 0], ["Prayer", 1]])
    expect(church.planning_versions.count).to eq(0)
  end

  it "loads from a YAML file" do
    file = Tempfile.new(["plan", ".yml"])
    file.write(plan.to_yaml)
    file.close

    described_class.new(church).call_file(file.path)

    expect(church.planning_ministries.count).to eq(3)
  ensure
    file&.unlink
  end

  it "refuses when the church already has a plan, and changes nothing" do
    Spirely::PlanningDomain.create!(church: church, name: "Existing", color: "#000000", position: 0)

    expect { described_class.new(church).call(plan) }.to raise_error(Spirely::PlanningImport::Error, /already/)
    expect(church.planning_domains.pluck(:name)).to eq(["Existing"])
  end

  it "loads nothing when one entry is invalid" do
    plan["domains"][1]["color"] = "blue"

    expect { described_class.new(church).call(plan) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(church.planning_domains.count).to eq(0)
  end
end
