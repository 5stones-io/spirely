require "rails_helper"

# Ministry Planning → Timeline: the plan's domains and ministries with the
# PCO Calendar dates and proposed events in a date range. Staff see the
# published version; admins can also look at the draft.
RSpec.describe "/api/v1/planning/timeline", type: :request do
  let(:church) { create(:church, enabled_modules: ["planning"]) }
  let(:admin) do
    create(:account).tap { |account| create(:membership, :admin, church: church, account: account) }
  end
  let(:staff) do
    create(:account).tap { |account| create(:membership, church: church, account: account, staff: true) }
  end
  let(:family) do
    create(:account).tap { |account| create(:membership, church: church, account: account) }
  end
  let(:leader) { church.people.create!(pco_person_id: "p1", first_name: "Lynn", last_name: "Ross") }
  let(:next_gen) { Spirely::PlanningDomain.create!(church: church, name: "Next Gen", color: "#E8891F") }
  let!(:youth) do
    Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "Youth", position: 0, leader: leader)
  end
  let(:range) { { from: "2027-01-01", to: "2027-03-31" } }

  before { use_tenant_host!(church) }

  def json = JSON.parse(response.body)

  def timeline(account, params = {})
    get "/api/v1/planning/timeline", params: range.merge(params), headers: auth_headers(account)
    json
  end

  def calendar_event(name, starts:, ministry: nil)
    church.calendar_events.create!(pco_event_id: SecureRandom.hex(4), name: name).tap do |e|
      starts.each do |at|
        e.instances.create!(church: church, pco_instance_id: SecureRandom.hex(4), starts_at: at, ends_at: at + 2.hours,
                            location: "Room 4", recurrence: "Weekly")
      end
      Spirely::PlanningAssignment.create!(church: church, calendar_event: e, ministry: ministry) if ministry
    end
  end

  def publish!
    Spirely::PlanningDraft.new(church).publish!(account: admin)
  end

  it "404s without the module" do
    church.update!(enabled_modules: ["kidsmin"])
    get "/api/v1/planning/timeline", params: range, headers: auth_headers(admin)
    expect(response).to have_http_status(:not_found)
  end

  it "is for staff and admins only" do
    get "/api/v1/planning/timeline", params: range, headers: auth_headers(family)
    expect(response).to have_http_status(:forbidden)

    get "/api/v1/planning/timeline", params: range, headers: auth_headers(staff)
    expect(response).to have_http_status(:ok)
  end

  it "needs a range of a year or less" do
    get "/api/v1/planning/timeline", params: { from: "2027-01-01", to: "2028-06-01" }, headers: auth_headers(admin)
    expect(response).to have_http_status(:unprocessable_entity)

    get "/api/v1/planning/timeline", params: { from: "nope", to: "2027-02-01" }, headers: auth_headers(admin)
    expect(response).to have_http_status(:unprocessable_entity)
  end

  describe "published" do
    it "shows staff nothing until a plan is published" do
      calendar_event("Youth Night", starts: [Time.zone.parse("2027-01-06 19:00")], ministry: youth)

      result = timeline(staff)

      expect(result).to include("view" => "published", "published" => nil, "domains" => [], "events" => [],
                                "proposals" => [])
    end

    it "shows the published lanes, dates in range and proposals" do
      night = calendar_event("Youth Night", ministry: youth,
                                            starts: [Time.zone.parse("2027-01-06 19:00"), Time.zone.parse("2027-05-05 19:00")])
      church.planning_proposals.create!(ministry: youth, name: "Lock-In", starts_on: "2027-02-12", ends_on: "2027-02-13",
                                        status: "confirmed", for_families: true)
      church.planning_proposals.create!(name: "Summer Picnic", starts_on: "2027-07-04")
      publish!

      result = timeline(staff)

      expect(result["view"]).to eq("published")
      expect(result["published"]).to include("number" => 1)
      expect(result["domains"]).to eq([
        { "id" => next_gen.id, "name" => "Next Gen", "color" => "#E8891F", "position" => 0,
          "ministries" => [{ "id" => youth.id, "name" => "Youth", "position" => 0, "leader_name" => "Lynn Ross" }] },
      ])
      expect(result["events"].size).to eq(1)
      expect(result["events"].first).to include("event_id" => night.id, "name" => "Youth Night", "ministry_id" => youth.id,
                                                "location" => "Room 4", "recurrence" => "Weekly", "canceled" => false,
                                                "all_day" => false)
      expect(Time.zone.parse(result["events"].first["starts_at"])).to eq(Time.zone.parse("2027-01-06 19:00"))
      expect(result["proposals"].map { |p| p["name"] }).to eq(["Lock-In"])
      expect(result["proposals"].first).to include("ministry_id" => youth.id, "starts_on" => "2027-02-12",
                                                   "ends_on" => "2027-02-13", "status" => "confirmed",
                                                   "kind" => "event", "for_families" => true)
    end

    it "keeps showing staff the published plan while the draft changes" do
      night = calendar_event("Youth Night", starts: [Time.zone.parse("2027-01-06 19:00")], ministry: youth)
      publish!

      youth.update!(name: "Students")
      Spirely::PlanningAssignment.where(calendar_event: night).delete_all
      church.planning_proposals.create!(ministry: youth, name: "New idea", starts_on: "2027-02-01")

      result = timeline(staff)

      expect(result["domains"].first["ministries"].first["name"]).to eq("Youth")
      expect(result["events"].first["ministry_id"]).to eq(youth.id)
      expect(result["proposals"]).to eq([])
    end

    it "lists dates of events that aren't in a ministry without one" do
      calendar_event("Office Party", starts: [Time.zone.parse("2027-01-08 12:00")])
      publish!

      expect(timeline(staff)["events"].first).to include("name" => "Office Party", "ministry_id" => nil)
    end

    it "leaves out removed dates and events" do
      event = calendar_event("Youth Night", starts: [Time.zone.parse("2027-01-06 19:00")], ministry: youth)
      publish!
      event.instances.update_all(removed_at: Time.current)

      expect(timeline(staff)["events"]).to eq([])
    end
  end

  describe "draft" do
    it "lets admins see the draft" do
      calendar_event("Youth Night", starts: [Time.zone.parse("2027-01-06 19:00")], ministry: youth)
      church.planning_proposals.create!(ministry: youth, name: "New idea", starts_on: "2027-02-01")

      result = timeline(admin, view: "draft")

      expect(result).to include("view" => "draft", "published" => nil)
      expect(result["domains"].first["ministries"].first).to include("name" => "Youth", "leader_name" => "Lynn Ross")
      expect(result["events"].first["ministry_id"]).to eq(youth.id)
      expect(result["proposals"].map { |p| p["name"] }).to eq(["New idea"])
    end

    it "shows staff the published plan even when they ask for the draft" do
      expect(timeline(staff, view: "draft")["view"]).to eq("published")
    end
  end
end
