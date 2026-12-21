require "rails_helper"

# Ministry Planning (module "planning"): domains, the ministries (lanes)
# inside them, and a draft that staff don't see until it's published.
RSpec.describe "/api/v1/admin/planning", type: :request do
  let(:church) { create(:church, enabled_modules: ["planning"]) }
  let(:admin) do
    create(:account, first_name: "Ann", last_name: "Admin").tap do |account|
      create(:membership, :admin, church: church, account: account)
    end
  end

  before { use_tenant_host!(church) }

  def json = JSON.parse(response.body)

  def plan
    get "/api/v1/admin/planning", headers: auth_headers(admin)
    expect(response).to have_http_status(:ok)
    json
  end

  def domain(name, color: "#7C5CD6")
    Spirely::PlanningDomain.create!(church: church, name: name, color: color,
                                    position: church.planning_domains.count)
  end

  def ministry(domain, name, leader: nil)
    Spirely::PlanningMinistry.create!(church: church, domain: domain, name: name, leader: leader,
                                      position: domain.ministries.count)
  end

  def publish!
    post "/api/v1/admin/planning/publish", headers: auth_headers(admin), as: :json
    expect(response).to have_http_status(:created)
  end

  def ministry_json(name)
    plan["domains"].flat_map { |d| d["ministries"] }.find { |m| m["name"] == name }
  end

  describe "access" do
    it "404s when the church doesn't have Ministry Planning on" do
      church.update!(enabled_modules: ["kidsmin"])

      get "/api/v1/admin/planning", headers: auth_headers(admin)

      expect(response).to have_http_status(:not_found)
      expect(json["code"]).to eq("module_disabled")
    end

    it "is admins only" do
      family = create(:account)
      create(:membership, church: church, account: family)

      get "/api/v1/admin/planning", headers: auth_headers(family)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "GET /api/v1/admin/planning" do
    it "starts empty with nothing published" do
      expect(plan).to eq("domains" => [], "changes" => [], "has_changes" => false, "published" => nil)
    end

    it "lists domains in order, each with its ministries in order and their leaders" do
      leader = church.people.create!(pco_person_id: "p1", first_name: "Lee", last_name: "Leader")
      worship = domain("Worship & Prayer")
      next_gen = domain("Next Gen", color: "#E8891F")
      ministry(worship, "Sunday Services", leader: leader)
      ministry(worship, "Prayer")
      ministry(next_gen, "Kids")

      body = plan

      expect(body["domains"].map { |d| d["name"] }).to eq(["Worship & Prayer", "Next Gen"])
      expect(body["domains"].first).to include("id" => worship.id, "color" => "#7C5CD6", "draft_status" => "new")
      expect(body["domains"].first["ministries"].map { |m| m["name"] }).to eq(["Sunday Services", "Prayer"])
      expect(body["domains"].first["ministries"].first).to include(
        "domain_id" => worship.id,
        "leader" => { "id" => leader.id, "name" => "Lee Leader" },
        "draft_status" => "new"
      )
    end

    it "leaves out deleted domains and ministries" do
      worship = domain("Worship")
      ministry(worship, "Gone").update!(archived_at: 1.day.ago)
      domain("Old").update!(archived_at: 1.day.ago)

      expect(plan["domains"].map { |d| d["name"] }).to eq(["Worship"])
      expect(plan["domains"].first["ministries"]).to eq([])
    end

    it "only shows this church's plan" do
      other = create(:church, enabled_modules: ["planning"])
      Spirely::PlanningDomain.create!(church: other, name: "Theirs", color: "#2F7DE1", position: 0)

      expect(plan["domains"]).to eq([])
    end
  end

  describe "domains" do
    it "adds a domain at the end" do
      domain("Worship")

      post "/api/v1/admin/planning/domains", params: { name: "Outreach", color: "#2F7DE1" },
                                             headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:created)
      expect(json).to include("name" => "Outreach", "color" => "#2F7DE1", "position" => 1)
    end

    it "rejects a color that isn't a hex color" do
      post "/api/v1/admin/planning/domains", params: { name: "Outreach", color: "blue" },
                                             headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["code"]).to eq("validation_error")
    end

    it "renames, recolors and reorders a domain" do
      first = domain("Worship")
      second = domain("Outreach")

      patch "/api/v1/admin/planning/domains/#{second.id}",
            params: { name: "Outreach & Missions", color: "#2F7DE1", position: 0 },
            headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      expect(plan["domains"].map { |d| d["name"] }).to eq(["Outreach & Missions", "Worship"])
      expect(first.reload.position).to eq(1)
    end

    it "won't delete a domain that still has ministries" do
      worship = domain("Worship")
      ministry(worship, "Prayer")

      delete "/api/v1/admin/planning/domains/#{worship.id}", headers: auth_headers(admin)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["code"]).to eq("domain_not_empty")
    end

    it "deletes an empty domain" do
      worship = domain("Worship")

      delete "/api/v1/admin/planning/domains/#{worship.id}", headers: auth_headers(admin)

      expect(response).to have_http_status(:no_content)
      expect(plan["domains"]).to eq([])
    end

    it "404s for another church's domain" do
      other = create(:church, enabled_modules: ["planning"])
      theirs = Spirely::PlanningDomain.create!(church: other, name: "Theirs", color: "#2F7DE1", position: 0)

      patch "/api/v1/admin/planning/domains/#{theirs.id}", params: { name: "Mine" },
                                                            headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:not_found)
      expect(theirs.reload.name).to eq("Theirs")
    end
  end

  describe "ministries" do
    it "adds a ministry to the end of its domain" do
      worship = domain("Worship")
      ministry(worship, "Sunday Services")

      post "/api/v1/admin/planning/ministries", params: { domain_id: worship.id, name: "Prayer" },
                                                headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:created)
      expect(json).to include("name" => "Prayer", "domain_id" => worship.id, "position" => 1, "leader" => nil)
    end

    it "sets and clears a leader" do
      worship = domain("Worship")
      prayer = ministry(worship, "Prayer")
      leader = church.people.create!(pco_person_id: "p1", first_name: "Lee")

      patch "/api/v1/admin/planning/ministries/#{prayer.id}", params: { leader_person_id: leader.id },
                                                               headers: auth_headers(admin), as: :json
      expect(json["leader"]).to eq("id" => leader.id, "name" => "Lee")

      patch "/api/v1/admin/planning/ministries/#{prayer.id}", params: { leader_person_id: nil },
                                                               headers: auth_headers(admin), as: :json
      expect(json["leader"]).to be_nil
    end

    it "won't take a leader from another church" do
      worship = domain("Worship")
      prayer = ministry(worship, "Prayer")
      outsider = create(:church).people.create!(pco_person_id: "p9", first_name: "Out")

      patch "/api/v1/admin/planning/ministries/#{prayer.id}", params: { leader_person_id: outsider.id },
                                                               headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(prayer.reload.leader).to be_nil
    end

    it "won't add a ministry to another church's domain" do
      other = create(:church, enabled_modules: ["planning"])
      theirs = Spirely::PlanningDomain.create!(church: other, name: "Theirs", color: "#2F7DE1", position: 0)

      post "/api/v1/admin/planning/ministries", params: { domain_id: theirs.id, name: "Sneaky" },
                                                headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(Spirely::PlanningMinistry.count).to eq(0)
    end

    it "moves a ministry to another domain at a position, closing the gap it left" do
      worship = domain("Worship")
      adults = domain("Adults")
      services = ministry(worship, "Sunday Services")
      prayer = ministry(worship, "Prayer")
      choir = ministry(worship, "Choir")
      mens = ministry(adults, "Men's Ministry")

      patch "/api/v1/admin/planning/ministries/#{prayer.id}", params: { domain_id: adults.id, position: 0 },
                                                               headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      domains = plan["domains"]
      expect(domains[0]["ministries"].map { |m| m["name"] }).to eq(["Sunday Services", "Choir"])
      expect(domains[1]["ministries"].map { |m| m["name"] }).to eq(["Prayer", "Men's Ministry"])
      expect([services, choir, prayer, mens].map { |m| m.reload.position }).to eq([0, 1, 0, 1])
    end

    it "deletes a ministry" do
      worship = domain("Worship")
      prayer = ministry(worship, "Prayer")

      delete "/api/v1/admin/planning/ministries/#{prayer.id}", headers: auth_headers(admin)

      expect(response).to have_http_status(:no_content)
      expect(plan["domains"].first["ministries"]).to eq([])
    end
  end

  describe "drafts and publishing" do
    it "publishes the draft as version 1 and then has nothing left to publish" do
      worship = domain("Worship")
      ministry(worship, "Prayer")

      post "/api/v1/admin/planning/publish", params: { note: "First plan" },
                                             headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:created)
      expect(json).to include("number" => 1, "note" => "First plan", "published_by" => "Ann Admin")

      body = plan
      expect(body["has_changes"]).to be(false)
      expect(body["changes"]).to eq([])
      expect(body["published"]).to include("number" => 1, "published_by" => "Ann Admin")
      expect(body["domains"].first["draft_status"]).to be_nil
      expect(body["domains"].first["ministries"].first["draft_status"]).to be_nil
    end

    it "refuses to publish when nothing changed" do
      publish_attempt = -> { post "/api/v1/admin/planning/publish", headers: auth_headers(admin), as: :json }

      publish_attempt.call
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["code"]).to eq("no_changes")

      ministry(domain("Worship"), "Prayer")
      publish!
      publish_attempt.call
      expect(json["code"]).to eq("no_changes")
    end

    it "lists what changed since the last publish" do
      worship = domain("Worship")
      adults = domain("Adults")
      prayer = ministry(worship, "Prayer")
      choir = ministry(worship, "Choir")
      mens = ministry(adults, "Men's")
      publish!

      prayer.update!(domain: adults, position: 1)
      choir.update!(name: "Worship Arts & Choir")
      mens.update!(archived_at: Time.current)
      ministry(adults, "Women's")
      worship.update!(color: "#000000")

      body = plan
      expect(body["has_changes"]).to be(true)
      expect(body["changes"]).to contain_exactly(
        { "action" => "updated", "item" => "domain", "id" => worship.id, "name" => "Worship", "fields" => ["color"] },
        { "action" => "moved", "item" => "ministry", "id" => prayer.id, "name" => "Prayer",
          "from" => "Worship", "to" => "Adults" },
        { "action" => "renamed", "item" => "ministry", "id" => choir.id, "name" => "Worship Arts & Choir",
          "from" => "Choir", "to" => "Worship Arts & Choir" },
        { "action" => "removed", "item" => "ministry", "id" => mens.id, "name" => "Men's" },
        hash_including("action" => "added", "item" => "ministry", "name" => "Women's")
      )
      expect(ministry_json("Prayer")["draft_status"]).to eq("moved")
      expect(ministry_json("Worship Arts & Choir")["draft_status"]).to eq("changed")
      expect(ministry_json("Women's")["draft_status"]).to eq("new")
    end

    it "notes a reordered domain once, not every ministry whose position shifted" do
      worship = domain("Worship")
      ministry(worship, "A")
      ministry(worship, "B")
      c = ministry(worship, "C")
      publish!

      patch "/api/v1/admin/planning/ministries/#{c.id}", params: { position: 0 },
                                                          headers: auth_headers(admin), as: :json

      expect(plan["changes"]).to eq([
        { "action" => "reordered", "item" => "domain", "id" => worship.id, "name" => "Worship" },
      ])
      expect(plan["domains"].first["ministries"].map { |m| m["draft_status"] }).to eq([nil, nil, nil])
    end

    it "discards the draft back to what was published" do
      worship = domain("Worship")
      adults = domain("Adults")
      prayer = ministry(worship, "Prayer")
      gone = ministry(adults, "Men's")
      publish!

      prayer.update!(domain: adults, name: "Prayer Team", position: 1)
      gone.update!(archived_at: Time.current)
      added = ministry(worship, "Brand New")
      new_domain = domain("Draft Only")

      post "/api/v1/admin/planning/discard", headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:ok)
      body = plan
      expect(body["has_changes"]).to be(false)
      expect(body["domains"].map { |d| [d["name"], d["ministries"].map { |m| m["name"] }] })
        .to eq([["Worship", ["Prayer"]], ["Adults", ["Men's"]]])
      expect(Spirely::PlanningMinistry.exists?(added.id)).to be(false)
      expect(Spirely::PlanningDomain.exists?(new_domain.id)).to be(false)
    end

    it "can't discard before anything is published" do
      ministry(domain("Worship"), "Prayer")

      post "/api/v1/admin/planning/discard", headers: auth_headers(admin), as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["code"]).to eq("nothing_published")
    end

    it "keeps every published version, newest first" do
      worship = domain("Worship")
      ministry(worship, "Prayer")
      publish!
      ministry(worship, "Choir")
      post "/api/v1/admin/planning/publish", params: { note: "Added choir" },
                                             headers: auth_headers(admin), as: :json

      get "/api/v1/admin/planning/versions", headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json.map { |v| v.slice("number", "note", "domains_count", "ministries_count") }).to eq([
        { "number" => 2, "note" => "Added choir", "domains_count" => 1, "ministries_count" => 2 },
        { "number" => 1, "note" => nil, "domains_count" => 1, "ministries_count" => 1 },
      ])
    end
  end
end
