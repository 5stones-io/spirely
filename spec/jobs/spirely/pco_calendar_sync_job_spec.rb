require "rails_helper"

RSpec.describe Spirely::PcoCalendarSyncJob do
  CALENDAR = "https://api.planningcenteronline.com/calendar/v2".freeze

  let(:church) { create(:church, enabled_modules: ["planning"]) }

  before do
    Spirely.configuration.encryption_key = SecureRandom.hex(32)
    create(:spirely_church_integration, church: church, access_token: "token")
    allow_any_instance_of(described_class).to receive(:sleep)
  end

  def stub_pco(path, body, status: 200)
    stub_request(:get, "#{CALENDAR}#{path}").with(query: hash_including({}))
      .to_return(status: status, body: body.to_json, headers: { "Content-Type" => "application/json" })
  end

  def stub_tags
    stub_pco("/tag_groups", {
      "data" => [{ "type" => "TagGroup", "id" => "g1", "attributes" => { "name" => "Event Type" },
                   "relationships" => { "tags" => { "data" => [{ "type" => "Tag", "id" => "t1" }] } } }],
      "included" => [{ "type" => "Tag", "id" => "t1", "attributes" => { "name" => "Class" } }],
    })
  end

  def instance(id, event_id, starts_at, tags: [], canceled: false)
    { "type" => "EventInstance", "id" => id,
      "attributes" => { "name" => "ignored", "starts_at" => starts_at.iso8601, "ends_at" => (starts_at + 2.hours).iso8601,
                        "all_day_event" => false, "canceled" => canceled, "location" => "Room 101",
                        "recurrence_description" => "Weekly" },
      "relationships" => { "event" => { "data" => { "type" => "Event", "id" => event_id } },
                           "tags" => { "data" => tags.map { |t| { "type" => "Tag", "id" => t } } } } }
  end

  def event(id, name, summary: nil)
    { "type" => "Event", "id" => id,
      "attributes" => { "name" => name, "summary" => summary, "visible_in_church_center" => true,
                        "approval_status" => "A" } }
  end

  def stub_instances(instances, events)
    stub_pco("/event_instances", { "data" => instances, "included" => events })
  end

  it "mirrors events in the window with their tags and instances" do
    stub_tags
    stub_instances([instance("i1", "e1", 2.days.from_now, tags: ["t1"]),
                    instance("i2", "e1", 9.days.from_now, tags: ["t1"], canceled: true)],
                   [event("e1", "Alpha Course", summary: "Ten weeks")])

    described_class.perform_now(church.id)

    event = church.calendar_events.sole
    expect(event).to have_attributes(pco_event_id: "e1", name: "Alpha Course", summary: "Ten weeks",
                                     visible_in_church_center: true, removed_at: nil)
    expect(event.tags).to eq([{ "id" => "t1", "name" => "Class", "group" => "Event Type" }])
    expect(event.instances.order(:starts_at).map { |i| [i.pco_instance_id, i.canceled] })
      .to eq([["i1", false], ["i2", true]])
    expect(event.instances.first).to have_attributes(location: "Room 101", recurrence: "Weekly")
    expect(church.sync_setting.calendar_last_synced_at).to be_present
  end

  it "asks only for standard instances inside the window" do
    stub_tags
    stub_instances([], [])

    described_class.perform_now(church.id)

    expect(a_request(:get, "#{CALENDAR}/event_instances").with(query: hash_including(
      "include" => "event,tags", "where" => hash_including("kind" => "standard", "starts_at" => hash_including("gte", "lte"))
    ))).to have_been_made
  end

  it "marks instances PCO no longer has, and events left with none" do
    stub_tags
    stub_instances([instance("i1", "e1", 2.days.from_now)], [event("e1", "Alpha")])
    described_class.perform_now(church.id)
    stub_instances([], [])

    described_class.perform_now(church.id)

    event = church.calendar_events.sole
    expect(event.instances.sole.removed_at).to be_present
    expect(event.removed_at).to be_present
  end

  it "keeps events whose instances are outside the window" do
    old = church.calendar_events.create!(pco_event_id: "e9", name: "Fall Fest 2023")
    old.instances.create!(church: church, pco_instance_id: "i9", starts_at: 3.years.ago, ends_at: 3.years.ago + 1.hour)
    stub_tags
    stub_instances([], [])

    described_class.perform_now(church.id)

    expect(old.reload.removed_at).to be_nil
    expect(old.instances.sole.removed_at).to be_nil
  end

  it "does nothing without Ministry Planning on" do
    church.update!(enabled_modules: ["kidsmin"])

    described_class.perform_now(church.id)

    expect(a_request(:get, /calendar/)).not_to have_been_made
  end

  it "records a 403 instead of raising" do
    stub_pco("/tag_groups", { "errors" => [] }, status: 403)

    described_class.perform_now(church.id)

    expect(church.sync_setting.calendar_access_denied_at).to be_present
  end
end
