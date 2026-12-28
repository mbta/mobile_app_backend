defmodule Mix.Tasks.AlertSummaries do
  @moduledoc """
  Prints the summary entities for current alerts from the configured V3 API, one per line.

  Usage:

      mix alert_summaries [ALERT_ID ...] [--locale en] [--context card|notification]

  With no alert IDs, every alert is printed. `*` means the summary entity matches any value.
  """
  use Mix.Task

  alias MBTAV3API.Repository
  alias MobileAppBackend.Alerts.SummaryEntityBuilder

  @shortdoc "Prints alert summary entities"

  # Only load config: starting the whole app would also start Oban, the database, and the pubsubs
  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, alert_ids} = OptionParser.parse!(args, strict: [locale: :string, context: :string])
    locale = Keyword.get(opts, :locale, "en")

    context =
      case Keyword.get(opts, :context, "notification") do
        "card" -> :card
        "notification" -> :notification
        other -> Mix.raise("Unknown context #{other}, expected card or notification")
      end

    Logger.configure(level: :error)
    start_dependencies()

    {:ok, %{data: alerts}} = Repository.alerts([])
    alerts = select_alerts(alerts, alert_ids)
    summaries = SummaryEntityBuilder.build_all(alerts, locale, context)

    alerts
    |> Enum.sort_by(& &1.id)
    |> Enum.each(&print_alert(&1, Map.get(summaries, &1.id, [])))
  end

  defp start_dependencies do
    Enum.each([:req, :nebulex, :sentry, :tzdata, :gettext], fn app ->
      {:ok, _} = Application.ensure_all_started(app)
    end)

    {:ok, _} =
      Supervisor.start_link(
        [
          {Finch, name: Finch.CustomPool},
          {MBTAV3API.ResponseCache, []},
          {MBTAV3API.RepositoryCache, []}
        ],
        strategy: :one_for_one
      )
  end

  defp select_alerts(alerts, []), do: alerts

  defp select_alerts(alerts, alert_ids) do
    selected = Enum.filter(alerts, &(&1.id in alert_ids))

    case alert_ids -- Enum.map(selected, & &1.id) do
      [] -> selected
      missing -> Mix.raise("Alerts not found: #{Enum.join(missing, ", ")}")
    end
  end

  defp print_alert(alert, []) do
    Mix.shell().info("#{alert.id} #{alert.effect} (no summaries)")
  end

  defp print_alert(alert, entities) do
    entities
    |> Enum.sort_by(&{&1.route_id, &1.direction_id, &1.stop_id, &1.trip_id})
    |> Enum.each(fn entity ->
      Mix.shell().info(
        "#{alert.id} #{alert.effect} " <>
          "route=#{entity.route_id || "*"} direction=#{entity.direction_id || "*"} " <>
          "stop=#{entity.stop_id || "*"} trip=#{entity.trip_id || "*"} | #{entity.summary}"
      )
    end)
  end
end
