require "yaml"

module Spirely
  # Loads a starting Ministry Planning plan into a church's draft, from a
  # hash or YAML file shaped like:
  #
  #   domains:
  #     - name: Worship & Prayer
  #       color: "#7C5CD6"
  #       ministries: [Sunday Services, Prayer]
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
      call(YAML.safe_load_file(path))
    end

    def call(plan)
      raise Error, "#{@church.slug} already has a ministry plan" if @church.planning_domains.exists?

      ActiveRecord::Base.transaction do
        Array(plan["domains"]).each_with_index do |d, i|
          domain = @church.planning_domains.create!(name: d["name"], color: d["color"], position: i)
          Array(d["ministries"]).each_with_index do |name, j|
            @church.planning_ministries.create!(domain: domain, name: name, position: j)
          end
        end
      end
    end
  end
end
