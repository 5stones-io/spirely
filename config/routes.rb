# Spirely::Engine.routes.draw — NOT Rails.application.routes.draw. Engine.root
# and Spirely::Application.root (config/application.rb) are the same
# directory in this repo, so Rails::Application's own conventional
# config/routes.rb loading AND this engine's conventional loading both point
# at this exact file; using Rails.application.routes.draw here either drew
# onto the wrong target (nothing reached a Spirely:: controller when mounted
# by a host app — every request silently fell through to the host's own
# catch-all instead) or, once routed through an explicit mount, collided
# ("Invalid route name, already in use") from being loaded twice into the
# same composite route set. Spirely::Engine.routes.draw draws onto exactly
# one target, the engine's own isolated route set, with no double-loading
# possible. Real, but currently untouched, cost of this: Spirely::Application
# (this repo's own standalone-app role, used only by its own dev server) now
# gets zero top-level routes — nothing currently depends on running this
# gem's own dev server directly, so not fixed here; would need genuinely
# separating Engine.root from Application.root (e.g. a real dummy/test app
# directory) to get both roles working from the same repo.
Spirely::Engine.routes.draw do
  # Leading slash — Rails' own built-in health controller, not
  # Spirely::Rails::HealthController, which isolate_namespace would
  # otherwise resolve this to.
  get "/up", to: "/rails/health#show"

  # Everything below is resolved to a specific church via Host header
  # (TenantResolution — verified custom domain, then slug subdomain, then
  # — this gem's own single-tenant fallback — the sole Church row if
  # exactly one exists), not a route constraint.
  #
  # No `scope module: "spirely"` wrapper — isolate_namespace Spirely
  # (lib/spirely/engine.rb) already auto-prepends that module for every
  # controller referenced below (Api::V1::... resolves as
  # Spirely::Api::V1::...); wrapping it again would double up to
  # Spirely::Spirely::....
  namespace :api do
    namespace :v1 do
      resource  :me, only: [:show], controller: "me"

      resource  :family,   only: [:show, :update]
      resources :children, only: [:index, :create, :update, :destroy]
      resources :family_posts, only: [:index, :show, :create, :update, :destroy] do
        member do
          post   :prayer, action: :pray
          delete :prayer, action: :stop_praying
          post   :answer
          post   :renew
          delete :tags, action: :remove_tags
        end
      end
      get "family_post_photos/:signed_id", to: "family_post_photos#show"

      # Feedback and requests (5ST-80): anyone at the church sends it and
      # sees their own; attachments open only through signed links.
      get  "feedback",               to: "feedback#index"
      post "feedback",               to: "feedback#create"
      get  "feedback/about_options", to: "feedback#about_options"
      get  "feedback_attachments/:signed_id", to: "feedback_attachments#show"

      resource  :sync_settings, only: [:show, :update]
      post "/sync/trigger", to: "sync#trigger"

      # Small Groups (5ST-55): a leader's/member's own schedule, and the
      # no-sign-in accept/decline page behind schedule emails and texts.
      # Ministry Planning timeline (staff: the published plan; admins: draft too).
      get    "planning/timeline",                       to: "planning_timeline#show"
      get    "my_groups",                               to: "my_groups#show"
      post   "my_groups/groups/:group_id/sign_up",       to: "my_groups#sign_up"
      put    "my_groups/groups/:group_id/schedule_slot", to: "my_groups#assign"
      delete "my_groups/groups/:group_id/schedule_slot", to: "my_groups#unassign"
      post   "my_groups/slots/:id/respond",              to: "my_groups#respond"
      get    "my_groups/follow_ups/:id",                 to: "my_groups#follow_up"
      post   "my_groups/follow_ups/:id/notes",           to: "my_groups#follow_up_notes"
      # Kudos (5ST-60): the signed-in adult's and their kids' points.
      get    "time_card",                                to: "time_card#show"
      post   "time_entries",                             to: "time_card#create"
      patch  "time_entries/:id",                         to: "time_card#update"
      delete "time_entries/:id",                         to: "time_card#destroy"
      # Staff's own tasks: only those assigned to them (admins manage all
      # through admin/tasks).
      get    "my_tasks",                                 to: "my_tasks#index"
      get    "my_tasks/:id",                             to: "my_tasks#show"
      patch  "my_tasks/:id",                             to: "my_tasks#update"
      get    "my_points",                                to: "my_points#show"
      post   "my_points/claim",                          to: "my_points#claim"
      get    "my_points/store",                          to: "my_points#store"
      patch  "my_points/leaderboard",                    to: "my_points#leaderboard"
      get    "recognition",                              to: "recognition#show"
      get    "recognition/recipients",                   to: "recognition#recipients"
      get    "recognition/leaderboard",                  to: "recognition#leaderboard"
      post   "shout_outs",                               to: "recognition#create"
      post   "my_points/redeem",                         to: "my_points#redeem"

      # Anonymous surveys (5ST-84): families answer on the church's site
      # with no sign-in.
      get    "surveys",                                  to: "surveys#index"
      get    "surveys/:slug",                            to: "surveys#show"
      post   "surveys/:slug/responses",                  to: "surveys#respond"
      # Create Account (5ST-85): families ask for an account on the
      # church's site, and new ones fill in a form staff approve. No sign-in.
      post   "account_requests",                         to: "account_requests#create"
      get    "family_signups/:token",                    to: "family_signups#show"
      patch  "family_signups/:token",                    to: "family_signups#update"

      get    "schedule_responses/:token",                to: "schedule_responses#show"
      post   "schedule_responses/:token",                to: "schedule_responses#create"

      namespace :admin do
        resource  :stats,      only: [:show]
        # `controller:` overrides needed — Rails' default pluralization for
        # a singular `resource` route expects a plural controller
        # (ConfigsController, PcoStatusesController), which doesn't match
        # the actual singular ConfigController/PcoStatusController classes.
        resource  :config,     only: [:show, :update], controller: "config" do
          get :connect_url
          delete :logo, on: :collection, action: :remove_logo
        end
        resource  :pco_status, only: [:show], controller: "pco_status"
        # Settings → Features: core features a church can turn off (5ST-81).
        resource  :features, only: [:show, :update], controller: "features"
        resource  :twilio_verification, only: [:create], controller: "twilio_verification" do
          post :confirm, on: :collection
        end
        resources :families, only: [:index, :show, :create] do
          post :invite, on: :member
          resources :guardians, only: [], controller: "guardian_invitations" do
            post :invite, on: :member
          end
        end
        resource  :staff, only: [:show], controller: "staff"
        resources :staff_invitations, only: [:create]
        resources :tasks, only: [:index, :show, :create, :update, :destroy]
        # Survey results (5ST-84).
        resources :surveys, only: [:index, :show, :update]
        resources :family_signups, only: [:index] do
          member do
            post :approve
            post :decline
          end
        end
        # Settings → which PCO group types are children's groups (shared
        # groups data, 5ST-51).
        resources :group_types, only: [:index, :update]
        # Small Groups module screens (5ST-52) — Overview tab, Groups tab
        # and group sheet.
        resources :groups, only: [:index, :show, :update] do
          # Meeting sheet (5ST-55): fill / clear / re-send one job.
          resource :schedule_slot, only: [:update, :destroy], controller: "group_schedule_slots" do
            post :resend
          end
        end
        resource  :group_schedule, only: [:show], controller: "group_schedule"
        # Attendance follow-ups (5ST-53).
        resources :group_nudges, only: [:index, :show, :update] do
          post :notes, on: :member
        end
        resource  :groups_overview, only: [:show], controller: "groups_overview"
        # Kudos (5ST-60). People are addressed by Planning Center person id
        # — someone can get points before they're synced as a Person.
        # Ministry Planning (module "planning"): the draft plan, publishing.
        get    "planning",                    to: "planning#show"
        get    "planning/versions",           to: "planning#versions"
        post   "planning/publish",            to: "planning#publish"
        post   "planning/discard",            to: "planning#discard"
        post   "planning/domains",            to: "planning#create_domain"
        patch  "planning/domains/:id",        to: "planning#update_domain"
        delete "planning/domains/:id",        to: "planning#destroy_domain"
        post   "planning/ministries",         to: "planning#create_ministry"
        patch  "planning/ministries/:id",     to: "planning#update_ministry"
        delete "planning/ministries/:id",     to: "planning#destroy_ministry"
        # …and which ministry each PCO Calendar event belongs to.
        get    "planning/events",             to: "planning_events#index"
        post   "planning/events/accept_suggestions", to: "planning_events#accept_suggestions"
        patch  "planning/events/:id",         to: "planning_events#update"
        # …and events planned in Spirely before they're in PCO.
        get    "planning/proposals",          to: "planning_proposals#index"
        post   "planning/proposals",          to: "planning_proposals#create"
        patch  "planning/proposals/:id",      to: "planning_proposals#update"
        delete "planning/proposals/:id",      to: "planning_proposals#destroy"
        get   "time_entries",                to: "time_entries#index"
        get   "time_categories",             to: "time_categories#index"
        post  "time_categories",             to: "time_categories#create"
        patch "time_categories/:id",         to: "time_categories#update"
        get   "staff/candidates",            to: "staff#candidates"
        patch "staff/members/:id",           to: "staff#update_member"
        get   "kudos",                       to: "kudos#overview"
        get   "kudos/people",                to: "kudos#people"
        get   "kudos/people/:pco_person_id", to: "kudos#person", constraints: { pco_person_id: %r{[^/]+} }
        post  "kudos/entries",               to: "kudos#create_entry"
        get   "kudos/settings",              to: "kudos#settings"
        patch "kudos/settings",              to: "kudos#update_settings"
        # Promo codes (5ST-61).
        get   "kudos/promo_codes",           to: "kudos#promo_codes"
        post  "kudos/promo_codes",           to: "kudos#create_promo_code"
        patch "kudos/promo_codes/:id",       to: "kudos#update_promo_code"
        get   "kudos/store/items",                 to: "kudos_store#items"
        post  "kudos/store/items",                 to: "kudos_store#create_item"
        patch "kudos/store/items/:id",             to: "kudos_store#update_item"
        get   "kudos/store/orders",                to: "kudos_store#orders"
        post  "kudos/store/orders/:id/fulfill",    to: "kudos_store#fulfill"
        post  "kudos/store/orders/:id/cancel",     to: "kudos_store#cancel"
        post  "kudos/store/checkout",              to: "kudos_store#checkout"
        get   "kudos/shout_outs",                  to: "kudos#shout_outs"
        patch "kudos/shout_outs/:id",              to: "kudos#update_shout_out"
        post  "kudos/shout_outs/:id/points",       to: "kudos#shout_out_points"
        resources :family_posts, only: [:index, :show, :destroy] do
          post :approve, on: :member
          post :reject, on: :member
          post   :prayer, on: :member, action: :pray
          delete :prayer, on: :member, action: :stop_praying
        end
        # Staff posts that tag children (5ST-78).
        get   "tagged_posts",          to: "tagged_posts#index"
        post  "tagged_posts",          to: "tagged_posts#create"
        get   "tagged_posts/children", to: "tagged_posts#children"
        get   "feedback",     to: "feedback#index"
        get   "feedback/:id", to: "feedback#show"
        patch "feedback/:id", to: "feedback#update"
      end

      resources :invitations, only: [:show], param: :token do
        post :accept, on: :member
      end
      resources :staff_invitations, only: [:show], param: :token do
        post :accept, on: :member
      end
    end
  end

  namespace :auth do
    get "pco/connect",  to: "pco#connect"
    get "pco/callback", to: "pco#callback"
  end

  # Ory Hydra login/consent bridge — Hydra redirects here, delegating the
  # actual credential check to Rodauth. See lib/spirely/hydra_client.rb.
  # Bare-HTML (no design investment) — this engine has no frontend of its
  # own. A host app with a real frontend (e.g. spirely-church) shadows this
  # with its own richer bridge/login+consent routes/controllers, declared
  # before it mounts this engine, so those win instead.
  #
  # Lives under Spirely::Bridge:: (not bare top-level Bridge::) for the same
  # isolation reason as everything else here, and so a host app's own
  # top-level Bridge:: controllers never collide with this gem's simpler
  # ones as two different classes claiming the same constant.
  namespace :bridge do
    get "login",          to: "login#show"
    get "login/callback", to: "login#callback"

    get  "consent", to: "consent#show"
    post "consent", to: "consent#create"
  end
end
