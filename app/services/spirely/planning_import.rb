require "yaml"

module Spirely
  # Loads a starting Ministry Planning plan into a church's draft, from a
  # hash or YAML file shaped like:
  #
  #   domains:
  #     - name: Worship & Prayer
  #       color: "#7C5CD6"
  #       ministries:
  #         - Sunday Services
  #         - name: Prayer
  #           proposals:
  #             - { name: Prayer and Fasting Day, starts_on: 2027-01-23, time: 10 AM to 4 PM }
  #   proposals:            # church-wide
  #     - { name: First day of school, starts_on: 2027-08-23, kind: notice }
  #
  # A proposal takes name, starts_on, and optionally ends_on, time, note,
  # kind (event, cancellation, notice), status (tentative, confirmed) and
  # for_families.
  #
  # Only into a church with no plan yet, and all or nothing. Nothing is
  # published: admins review the draft and publish it themselves.
  # `bin/rails "spirely:planning:import[slug,path/to/plan.yml]"`.
  class PlanningImport
    class Error < StandardError; end

    def initialize(church)
      @church = church
    end

    def call_file(path)
      call(YAML.safe_load_file(path, permitted_classes: [Date]))
    end

    def call(plan)
      raise Error, "#{@church.slug} already has a ministry plan" if @church.planning_domains.exists?

      ActiveRecord::Base.transaction do
        Array(plan["domains"]).each_with_index do |d, i|
          domain = @church.planning_domains.create!(name: d["name"], color: d["color"], position: i)
          Array(d["ministries"]).each_with_index do |m, j|
            m = { "name" => m } unless m.is_a?(Hash)
            ministry = @church.planning_ministries.create!(domain: domain, name: m["name"], position: j)
            Array(m["proposals"]).each { |p| create_proposal(p, ministry) }
          end
        end
        Array(plan["proposals"]).each { |p| create_proposal(p, nil) }
      end
    end

    private

    def create_proposal(p, ministry)
      @church.planning_proposals.create!(
        ministry: ministry, name: p["name"], starts_on: p["starts_on"], ends_on: p["ends_on"],
        time_note: p["time"], note: p["note"], kind: p["kind"] || "event", status: p["status"] || "tentative",
        for_families: p["for_families"] == true
      )
    end
  end
end
