# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase

config :ex_aws, http_client: ExAws.Request.Req

config :mobile_app_backend,
  ecto_repos: [MobileAppBackend.Repo]

config :mobile_app_backend,
  generators: [timestamp_type: :utc_datetime]

config :mobile_app_backend, :gettext_backend, MobileAppBackend.Gettext

config :mobile_app_backend,
  default_locale_code: "en",
  locale_codes: ["en", "es", "fr", "ht", "pt-BR", "vi", "zh-Hans-CN", "zh-Hant-TW"]

config :ex_cldr,
  default_locale: "en",
  default_backend: MobileAppBackend.Cldr

config :mobile_app_backend, alerts_broadcast_interval_ms: 500
config :mobile_app_backend, alerts_with_summaries_broadcast_interval_ms: 60_000
config :mobile_app_backend, predictions_broadcast_interval_ms: 5_000
config :mobile_app_backend, vehicles_broadcast_interval_ms: 500

config :mobile_app_backend, :redirect_http?, false

config :mobile_app_backend, MBTAV3API.ResponseCache,
  gc_interval: :timer.hours(12),
  allocated_memory: 2_000_000_000,
  stats: true,
  telemetry_prefix: [:mbtav3api, :response_cache]

config :mobile_app_backend, MBTAV3API.RepositoryCache,
  gc_interval: :timer.hours(2),
  allocated_memory: 2_000_000_000,
  stats: true,
  telemetry_prefix: [:mbtav3api, :repository_cache]

config :mobile_app_backend, MobileAppBackend.Search.Algolia.Cache,
  gc_interval: :timer.hours(6),
  allocated_memory: 250_000_000,
  stats: true

# Configures the endpoint
config :mobile_app_backend, MobileAppBackendWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: MobileAppBackendWeb.ErrorHTML, json: MobileAppBackendWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: MobileAppBackend.PubSub,
  live_view: [signing_salt: "EPNVgKKu"]

config :mobile_app_backend, MobileAppBackend.Search.Algolia,
  route_index: "routes_test",
  stop_index: "stops_test"

config :mobile_app_backend, MobileAppBackend.GlobalDataCache, update_ms: :timer.minutes(5)

config :mobile_app_backend, Oban,
  engine: Oban.Engines.Basic,
  plugins: [
    {Oban.Plugins.Cron,
     crontab: [
       {"@daily", MobileAppBackend.Notifications.DeliveredNotificationPruner},
       {"* * * * *", MobileAppBackend.Notifications.Scheduler},
       # TODO: Hourly after done testing
       {"* * * * *", MobileAppBackend.Notifications.FcmTokenUserPruner},
       {"@hourly", MobileAppBackend.Notifications.StatsReporter}
     ],
     timezone: "America/New_York"},
    {Oban.Plugins.Lifeline, rescue_after: :timer.minutes(5)},
    {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
    Oban.Plugins.Reindexer
  ],
  queues: [default: [limit: 10, paused: true]],
  repo: MobileAppBackend.Repo

config :mobile_app_backend, :logger, [
  {:handler, :sentry_handler, Sentry.LoggerHandler,
   %{
     config: %{metadata: :all}
   }}
]

config :mobile_app_backend, Util.GCP.FCM, project: "projects/mbta-app-c574d"

config :gettext, plural_forms: MobileAppBackend.Gettext.Plural

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.27.3",
  default: [
    args:
      ~w(js/app.js --bundle --target=es2017 --outdir=../priv/static/assets --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.0.9",
  default: [
    args: ~w(
      --config=tailwind.config.js
      --input=css/app.css
      --output=../priv/static/assets/app.css
    ),
    cd: Path.expand("../assets", __DIR__)
  ]

# Configures Elixir's Logger
config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :user_agent]

# Increase drop mode threshold from the default to accommodate periodic
# bursts of >200 log messages during notifications processing
config :logger, :default_handler, config: [drop_mode_qlen: 500]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Filter FCM tokens from logs
config :phoenix, :filter_parameters, ["fcm_token", "fcm_installation_id"]
config :logster, :filter_parameters, ["fcm_token", "fcm_installation_id"]

# Use Req for making HTTP requests
config :mobile_app_backend, MobileAppBackend.HTTP, Req

# Use ServerSentEventStage for making SSE requests
config :mobile_app_backend, MobileAppBackend.SSE, ServerSentEventStage

# 24 hours in seconds
max_session_time = 24 * 60 * 60

config :mobile_app_backend, MobileAppBackendWeb.UserAuth,
  max_session_time: max_session_time,
  # 8 hours in seconds
  idle_time: 8 * 60 * 60

# Use Ueberauth for keycloak authentication
config :ueberauth, Ueberauth,
  providers: [
    keycloak: {
      Ueberauth.Strategy.Oidcc,
      issuer: :keycloak_issuer,
      userinfo: true,
      uid_field: "email",
      scopes: ~w(openid profile email),
      authorization_params: %{max_age: "#{max_session_time}"},
      authorization_params_passthrough: ~w(prompt login_hint)
    }
  ]

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
