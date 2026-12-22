module Spirely
  # Ministry Planning: a likely ministry for each unassigned PCO Calendar
  # event, for staff to accept or ignore. PCO has no ministry field, so
  # these are guesses, tried in this order:
  #
  #   "tag"       — the event has a tag named like a ministry
  #   "same_name" — an event with the same name is already in a ministry
  #                 (most common one wins); recurring things are often
  #                 separate PCO events with one name
  #   "name"      — a ministry's name appears in the event's name, the
  #                 longest such name winning ("Sunday School" over "Youth")
  #
  # Uses the draft's assignments, so accepting one suggestion can lead to
  # more on the next look.
  class PlanningSuggestions
    def initialize(church)
      @church = church
    end

    # { event id => { ministry_id:, reason: } } for the given unassigned
    # events that have a suggestion.
    def for(events)
      events.each_with_object({}) do |event, out|
        suggestion = suggest(event)
        out[event.id] = suggestion if suggestion
      end
    end

    private

    def suggest(event)
      by_tag(event) || by_same_name(event) || by_name(event)
    end

    def by_tag(event)
      event.tag_names.each do |tag|
        id = ministries_by_name[normalize(tag)]
        return { ministry_id: id, reason: "tag" } if id
      end
      nil
    end

    def by_same_name(event)
      id = assigned_by_name[normalize(event.name)]
      id && { ministry_id: id, reason: "same_name" }
    end

    def by_name(event)
      name = " #{normalize(event.name)} "
      match = ministries_longest_first.find { |ministry_name, _| name.include?(" #{ministry_name} ") }
      match && { ministry_id: match.last, reason: "name" }
    end

    def normalize(text) = text.to_s.downcase.gsub(/[^a-z0-9]+/, " ").squish

    def ministries
      @ministries ||= @church.planning_ministries.active.ordered.pluck(:name, :id)
                             .map { |name, id| [normalize(name), id] }.reject { |name, _| name.empty? }
    end

    def ministries_by_name = @ministries_by_name ||= ministries.reverse.to_h

    def ministries_longest_first = @ministries_longest_first ||= ministries.sort_by { |name, _| -name.length }

    # Most common ministry per assigned event name.
    def assigned_by_name
      @assigned_by_name ||= begin
        active = @church.planning_ministries.active.select(:id)
        rows = @church.planning_assignments.where(ministry_id: active).joins(:calendar_event)
                      .pluck("spirely_calendar_events.name", :ministry_id)
        rows.group_by { |name, _| normalize(name) }.transform_values do |pairs|
          pairs.map(&:last).tally.max_by { |id, count| [count, -id] }.first
        end
      end
    end
  end
end
