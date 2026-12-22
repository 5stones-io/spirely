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

  it "loads proposed events, in a ministry or church-wide" do
    plan["domains"][0]["ministries"][1] = {
      "name" => "Prayer",
      "proposals" => [{ "name" => "Prayer and Fasting Day", "starts_on" => "2027-01-23", "time" => "10 AM to 4 PM",
                        "status" => "confirmed" }],
    }
    plan["proposals"] = [
      { "name" => "Last day of school", "starts_on" => "2027-06-16", "kind" => "notice", "note" => "Early release" },
      { "name" => "Kids Camp", "starts_on" => "2027-07-05", "ends_on" => "2027-07-09", "for_families" => true },
    ]

    described_class.new(church).call(plan)

    prayer = church.planning_proposals.find_by!(name: "Prayer and Fasting Day")
    expect(prayer).to have_attributes(ministry: church.planning_ministries.find_by!(name: "Prayer"),
                                      starts_on: Date.new(2027, 1, 23), ends_on: nil, time_note: "10 AM to 4 PM",
                                      status: "confirmed", kind: "event")
    expect(church.planning_proposals.find_by!(name: "Last day of school"))
      .to have_attributes(ministry: nil, kind: "notice", status: "tentative", note: "Early release")
    expect(church.planning_proposals.find_by!(name: "Kids Camp"))
      .to have_attributes(ends_on: Date.new(2027, 7, 9), for_families: true)
  end
end
