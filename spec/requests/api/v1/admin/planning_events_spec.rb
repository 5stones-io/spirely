require "rails_helper"

# Ministry Planning: putting PCO Calendar events (mirrored by
# PcoCalendarSyncJob) into ministries. Assignments are part of the draft,
# like the lanes themselves.
RSpec.describe "/api/v1/admin/planning/events", type: :request do
  let(:church) { create(:church, enabled_modules: ["planning"]) }
  let(:admin) do
    create(:account).tap { |account| create(:membership, :admin, church: church, account: account) }
  end
  let(:next_gen) { Spirely::PlanningDomain.create!(church: church, name: "Next Gen", color: "#E8891F") }
  let!(:youth) { Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "Youth", position: 0) }
  let!(:sunday_school) do
    Spirely::PlanningMinistry.create!(church: church, domain: next_gen, name: "Sunday School", position: 1)
  end

  before { use_tenant_host!(church) }

  def json = JSON.parse(response.body)

  def calendar_event(name, tags: [], starts: [3.days.from_now])
    church.calendar_events.create!(pco_event_id: SecureRandom.hex(4), name: name,
                                   tags: tags.map { |t| { "id" => t, "name" => t, "group" => "Ministry" } }).tap do |e|
      starts.each do |at|
        e.instances.create!(church: church, pco_instance_id: SecureRandom.hex(4), starts_at: at, ends_at: at + 1.hour)
      end
    end
  end

  def events(params = {})
    get "/api/v1/admin/planning/events", params: params, headers: auth_headers(admin)
    expect(response).to have_http_status(:ok)
    json
  end

  def assign(event, ministry)
    patch "/api/v1/admin/planning/events/#{event.id}", params: { ministry_id: ministry&.id },
                                                      headers: auth_headers(admin), as: :json
  end

  def plan
    get "/api/v1/admin/planning", headers: auth_headers(admin)
    json
  end

  def publish!
    post "/api/v1/admin/planning/publish", headers: auth_headers(admin), as: :json
    expect(response).to have_http_status(:created)
  end

  it "404s without the module" do
    church.update!(enabled_modules: ["kidsmin"])
    get "/api/v1/admin/planning/events", headers: auth_headers(admin)
    expect(response).to have_http_status(:not_found)
  end

  describe "listing" do
    it "lists current events with their dates, tags and ministry" do
      event = calendar_event("Youth Lock-In", tags: ["Special Event"], starts: [10.days.from_now, 3.days.from_now])
      church.calendar_events.create!(pco_event_id: "gone", name: "Gone", removed_at: 1.day.ago)

      list = events["events"]

      expect(list.size).to eq(1)
      expect(list.first).to include("id" => event.id, "name" => "Youth Lock-In", "ministry_id" => nil,
                                    "tags" => ["Special Event"], "instances_count" => 2)
      expect(Time.zone.parse(list.first["first_starts_at"])).to be_within(1.second).of(3.days.from_now)
      expect(Time.zone.parse(list.first["last_starts_at"])).to be_within(1.second).of(10.days.from_now)
    end

    it "filters by status and ministry, and counts what's unassigned" do
      a = calendar_event("Youth Night")
      calendar_event("Office Closed")
      assign(a, youth)

      expect(events(status: "unassigned")["events"].map { |e| e["name"] }).to eq(["Office Closed"])
      expect(events(status: "assigned")["events"].map { |e| e["name"] }).to eq(["Youth Night"])
      expect(events(ministry_id: youth.id)["events"].map { |e| e["name"] }).to eq(["Youth Night"])
      expect(events["counts"]).to eq("all" => 2, "assigned" => 1, "unassigned" => 1)
    end

    it "searches by name" do
      calendar_event("Youth Night")
      calendar_event("Office Closed")

      expect(events(q: "youth")["events"].map { |e| e["name"] }).to eq(["Youth Night"])
    end
  end

  describe "suggestions" do
    it "suggests a ministry from a tag with its name" do
      calendar_event("Fall Kickoff", tags: ["Sunday School"])

      expect(events["events"].first["suggestion"]).to eq("ministry_id" => sunday_school.id, "reason" => "tag")
    end

    it "suggests the ministry of an assigned event with the same name" do
      assign(calendar_event("Lock-In"), youth)
      calendar_event("lock-in ")

      unassigned = events(status: "unassigned")["events"].first
      expect(unassigned["suggestion"]).to eq("ministry_id" => youth.id, "reason" => "same_name")
    end

    it "suggests a ministry named in the event's name, the longest match first" do
      calendar_event("Youth Sunday School Day")

      expect(events["events"].first["suggestion"]).to eq("ministry_id" => sunday_school.id, "reason" => "name")
    end

    it "suggests nothing when nothing matches, or once assigned" do
      calendar_event("Staff Meeting")
      assign(calendar_event("Youth Night"), youth)

      expect(events["events"].map { |e| e["suggestion"] }).to eq([nil, nil])
    end

    it "accepts suggestions for the events given" do
      a = calendar_event("Youth Night")
      b = calendar_event("Sunday School Picnic")
      c = calendar_event("Staff Meeting")

      post "/api/v1/admin/planning/events/accept_suggestions", params: { event_ids: [a.id, b.id, c.id] },
                                                              headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      expect(json["assigned"]).to eq(2)
      expect(church.planning_assignments.pluck(:calendar_event_id, :ministry_id))
        .to contain_exactly([a.id, youth.id], [b.id, sunday_school.id])
    end
  end

  describe "assigning" do
    it "assigns, moves and unassigns an event" do
      event = calendar_event("Youth Night")

      assign(event, youth)
      expect(response).to have_http_status(:ok)
      expect(json).to include("ministry_id" => youth.id, "draft_status" => "new")

      assign(event, sunday_school)
      expect(church.planning_assignments.sole.ministry_id).to eq(sunday_school.id)

      assign(event, nil)
      expect(json["ministry_id"]).to be_nil
      expect(church.planning_assignments).to be_empty
    end

    it "won't assign to another church's or a deleted ministry" do
      other = create(:church, enabled_modules: ["planning"])
      foreign_domain = Spirely::PlanningDomain.create!(church: other, name: "X", color: "#000000")
      foreign = Spirely::PlanningMinistry.create!(church: other, domain: foreign_domain, name: "X")

      assign(calendar_event("Youth Night"), foreign)
      expect(response).to have_http_status(:not_found)

      youth.update!(archived_at: Time.current)
      assign(calendar_event("Youth Night 2"), youth)
      expect(response).to have_http_status(:not_found)
    end

    it "404s for another church's event" do
      other = create(:church)
      event = other.calendar_events.create!(pco_event_id: "x", name: "Theirs")

      assign(event, youth)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "in the draft" do
    it "lists assignment changes per ministry until published" do
      a = calendar_event("Youth Night")
      b = calendar_event("Lock-In")
      assign(a, youth)
      assign(b, youth)

      expect(plan["changes"]).to include(
        { "action" => "events_changed", "item" => "ministry", "id" => youth.id, "name" => "Youth",
          "added" => 2, "removed" => 0 }
      )

      publish!
      expect(plan["has_changes"]).to be(false)
      expect(church.planning_versions.sole.snapshot["assignments"])
        .to contain_exactly({ "event_id" => a.id, "ministry_id" => youth.id },
                            { "event_id" => b.id, "ministry_id" => youth.id })

      assign(b, sunday_school)
      changes = plan["changes"].select { |c| c["action"] == "events_changed" }
      expect(changes).to contain_exactly(
        hash_including("id" => youth.id, "added" => 0, "removed" => 1),
        hash_including("id" => sunday_school.id, "added" => 1, "removed" => 0)
      )
      expect(events["events"].find { |e| e["id"] == b.id }["draft_status"]).to eq("moved")
    end

    it "lets a change of assignments alone be published" do
      publish!
      assign(calendar_event("Youth Night"), youth)

      expect(plan["has_changes"]).to be(true)
      publish!
    end

    it "discard puts assignments back the way they were published" do
      a = calendar_event("Youth Night")
      b = calendar_event("Lock-In")
      assign(a, youth)
      publish!

      assign(a, sunday_school)
      assign(b, youth)
      post "/api/v1/admin/planning/discard", headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      expect(church.planning_assignments.pluck(:calendar_event_id, :ministry_id)).to eq([[a.id, youth.id]])
    end

    it "deleting a ministry unassigns its events, and discard brings them back" do
      a = calendar_event("Youth Night")
      assign(a, youth)
      publish!

      delete "/api/v1/admin/planning/ministries/#{youth.id}", headers: auth_headers(admin)
      expect(church.planning_assignments).to be_empty

      post "/api/v1/admin/planning/discard", headers: auth_headers(admin), as: :json
      expect(church.planning_assignments.pluck(:calendar_event_id, :ministry_id)).to eq([[a.id, youth.id]])
    end
  end
end
