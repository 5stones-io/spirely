require "rails_helper"

# Ministry Planning: proposed events, planned in Spirely before they're in
# PCO. Part of the draft, like the lanes.
RSpec.describe "/api/v1/admin/planning/proposals", type: :request do
  let(:church) { create(:church, enabled_modules: ["planning"]) }
  let(:admin) do
    create(:account).tap { |account| create(:membership, :admin, church: church, account: account) }
  end
  let(:next_gen) { Spirely::PlanningDomain.create!(church: church, name: "Next Gen", color: "#E8891F") }
  let!(:kids) { Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "Kids", position: 0) }
  let!(:rangers) { Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "Rangers", position: 1) }

  before { use_tenant_host!(church) }

  def json = JSON.parse(response.body)

  def proposal(name, ministry: kids, starts_on: Date.new(2027, 3, 20), **attrs)
    church.planning_proposals.create!(name: name, ministry: ministry, starts_on: starts_on, **attrs)
  end

  def list(params = {})
    get "/api/v1/admin/planning/proposals", params: params, headers: auth_headers(admin)
    expect(response).to have_http_status(:ok)
    json["proposals"]
  end

  def create_proposal(params)
    post "/api/v1/admin/planning/proposals", params: params, headers: auth_headers(admin), as: :json
  end

  def plan
    get "/api/v1/admin/planning", headers: auth_headers(admin)
    json
  end

  def publish!
    post "/api/v1/admin/planning/publish", headers: auth_headers(admin), as: :json
    expect(response).to have_http_status(:created)
  end

  def discard!
    post "/api/v1/admin/planning/discard", headers: auth_headers(admin), as: :json
    expect(response).to have_http_status(:ok)
  end

  it "404s without the module, and is admins only" do
    family = create(:account)
    create(:membership, church: church, account: family)
    get "/api/v1/admin/planning/proposals", headers: auth_headers(family)
    expect(response).to have_http_status(:forbidden)

    church.update!(enabled_modules: ["kidsmin"])
    get "/api/v1/admin/planning/proposals", headers: auth_headers(admin)
    expect(response).to have_http_status(:not_found)
  end

  describe "creating and listing" do
    it "creates a proposed event and lists it in date order" do
      proposal("Award Night", starts_on: Date.new(2027, 9, 8))

      create_proposal(ministry_id: kids.id, name: "Kids Camp", starts_on: "2027-07-05", ends_on: "2027-07-09",
                      time_note: "9 AM to 2 PM", note: "Jul 5 is a holiday", status: "tentative", for_families: true)

      expect(response).to have_http_status(:created)
      expect(json).to include("name" => "Kids Camp", "ministry_id" => kids.id, "starts_on" => "2027-07-05",
                              "ends_on" => "2027-07-09", "time_note" => "9 AM to 2 PM", "kind" => "event",
                              "status" => "tentative", "for_families" => true, "draft_status" => "new",
                              "calendar_event" => nil)
      expect(list.map { |p| p["name"] }).to eq(["Kids Camp", "Award Night"])
    end

    it "takes church-wide ones and notices without a ministry" do
      create_proposal(name: "First day of school", starts_on: "2027-08-23", kind: "notice")

      expect(response).to have_http_status(:created)
      expect(json).to include("ministry_id" => nil, "kind" => "notice")
    end

    it "filters by ministry and date range" do
      proposal("Derby", ministry: rangers, starts_on: Date.new(2027, 4, 24))
      proposal("Camp", starts_on: Date.new(2027, 7, 5), ends_on: Date.new(2027, 7, 9))
      proposal("Party", starts_on: Date.new(2027, 12, 19))

      expect(list(ministry_id: rangers.id).map { |p| p["name"] }).to eq(["Derby"])
      expect(list(from: "2027-07-08", to: "2027-07-31").map { |p| p["name"] }).to eq(["Camp"])
    end

    it "rejects bad input" do
      create_proposal(ministry_id: kids.id, name: "", starts_on: "2027-07-05")
      expect(response).to have_http_status(:unprocessable_entity)

      create_proposal(ministry_id: kids.id, name: "Camp", starts_on: "2027-07-05", ends_on: "2027-07-01")
      expect(response).to have_http_status(:unprocessable_entity)

      create_proposal(ministry_id: kids.id, name: "Camp", starts_on: "2027-07-05", status: "maybe")
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "won't use another church's ministry or calendar event" do
      other = create(:church, enabled_modules: ["planning"])
      domain = Spirely::PlanningDomain.create!(church: other, name: "X", color: "#000000")
      theirs = Spirely::PlanningMinistry.create!(church: other, domain: domain, name: "X")
      event = other.calendar_events.create!(pco_event_id: "x", name: "Theirs")

      create_proposal(ministry_id: theirs.id, name: "Camp", starts_on: "2027-07-05")
      expect(response).to have_http_status(:not_found)

      create_proposal(ministry_id: kids.id, name: "Camp", starts_on: "2027-07-05", calendar_event_id: event.id)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "updating" do
    it "confirms, moves and links one to its PCO event" do
      camp = proposal("Camp", status: "tentative")
      event = church.calendar_events.create!(pco_event_id: "e1", name: "JCC Kidz Kids Camp")

      patch "/api/v1/admin/planning/proposals/#{camp.id}",
            params: { status: "confirmed", ministry_id: rangers.id, calendar_event_id: event.id },
            headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("status" => "confirmed", "ministry_id" => rangers.id,
                              "calendar_event" => { "id" => event.id, "name" => "JCC Kidz Kids Camp" })
    end

    it "makes one church-wide" do
      camp = proposal("Camp")

      patch "/api/v1/admin/planning/proposals/#{camp.id}", params: { ministry_id: nil },
                                                          headers: auth_headers(admin), as: :json

      expect(json["ministry_id"]).to be_nil
    end
  end

  describe "in the draft" do
    it "lists changes per ministry, publishes them and badges edits" do
      proposal("Camp")
      proposal("Derby", ministry: rangers)
      proposal("Easter", ministry: nil)

      expect(plan["changes"]).to include(
        { "action" => "proposals_changed", "item" => "ministry", "id" => kids.id, "name" => "Kids",
          "added" => 1, "removed" => 0, "changed" => 0 },
        { "action" => "proposals_changed", "item" => "church", "name" => "Church-wide",
          "added" => 1, "removed" => 0, "changed" => 0 }
      )

      publish!
      expect(plan["has_changes"]).to be(false)
      expect(church.planning_versions.sole.snapshot["proposals"].map { |p| p["name"] })
        .to contain_exactly("Camp", "Derby", "Easter")

      camp = church.planning_proposals.find_by!(name: "Camp")
      patch "/api/v1/admin/planning/proposals/#{camp.id}", params: { starts_on: "2027-07-12" },
                                                          headers: auth_headers(admin), as: :json
      expect(json["draft_status"]).to eq("changed")
      expect(plan["changes"]).to include(hash_including("action" => "proposals_changed", "id" => kids.id,
                                                        "changed" => 1))
    end

    it "deleting a published one archives it and discard brings it back as it was" do
      camp = proposal("Camp")
      publish!

      patch "/api/v1/admin/planning/proposals/#{camp.id}", params: { name: "Big Camp" },
                                                          headers: auth_headers(admin), as: :json
      delete "/api/v1/admin/planning/proposals/#{camp.id}", headers: auth_headers(admin)
      expect(response).to have_http_status(:no_content)
      expect(list).to be_empty
      proposal("New idea")

      discard!

      expect(list.map { |p| p["name"] }).to eq(["Camp"])
      expect(church.planning_proposals.reload.where(name: "New idea")).to be_empty
    end

    it "deleting a ministry takes its proposals with it, and discard brings both back" do
      proposal("Derby", ministry: rangers)
      publish!

      delete "/api/v1/admin/planning/ministries/#{rangers.id}", headers: auth_headers(admin)
      expect(list).to be_empty

      discard!
      expect(list.map { |p| [p["name"], p["ministry_id"]] }).to eq([["Derby", rangers.id]])
    end

    it "deleting a new ministry deletes its new proposals" do
      lego = Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "LEGO", position: 2)
      proposal("Build day", ministry: lego)

      delete "/api/v1/admin/planning/ministries/#{lego.id}", headers: auth_headers(admin)

      expect(response).to have_http_status(:no_content)
      expect(church.planning_proposals.reload).to be_empty
    end

    it "discard moves a published proposal back out of a new ministry before deleting that ministry" do
      derby = proposal("Derby", ministry: rangers)
      publish!
      lego = Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "LEGO", position: 2)
      derby.update!(ministry: lego)

      discard!

      expect(derby.reload).to have_attributes(ministry_id: rangers.id, archived_at: nil)
      expect(Spirely::PlanningMinistry.exists?(lego.id)).to be(false)
    end
  end
end
