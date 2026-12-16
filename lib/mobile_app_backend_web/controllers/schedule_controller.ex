defmodule MobileAppBackendWeb.ScheduleController do
  use MobileAppBackendWeb, :controller
  require Logger

  alias MBTAV3API.JsonApi
  alias MBTAV3API.Repository
  alias MBTAV3API.RoutePattern
  alias MBTAV3API.Schedule
  alias MBTAV3API.Stop
  alias MBTAV3API.Transfer
  alias MobileAppBackend.GlobalDataCache

  @max_transfers 5

  @typep transfer_step :: %{
           trip: MBTAV3API.Trip.t(),
           stop_ids: [String.t()],
           payload: map(),
           next_transfer: Transfer.t() | nil
         }

  @spec schedules(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def schedules(conn, %{"trip_id" => trip_id}), do: schedules_by_trip(conn, trip_id)

  def schedules(conn, %{"stop_ids" => stop_ids_concat, "date_time" => date_time_string} = params),
    do: schedules_by_stops(conn, stop_ids_concat, date_time_string, params)

  # Returns schedules for all the stops on a trip.
  #
  # Parameters:
  #
  # * `trip_id` : The trip to get schedules for
  #
  # Responds with one of:
  #
  # * `%{type: :schedules, schedules: [Schedule.t()], transfers: [transfer]}` when the trip has
  #   schedules
  # * `%{type: :stop_ids, stop_ids: [String.t()], transfers: [transfer]}` for added trips that have
  #   no schedules, using the stops of the representative trip for the trip's route pattern
  # * `%{type: :unknown}` when the stops for an added trip can't be determined
  #
  # `transfers` is the ordered chain of in-seat transfers that riders can stay on the vehicle for
  # after the trip ends (see `build_transfers/3` for when the chain stops). Each transfer is
  # `%{trip: Trip.t(), transfer_stop_id: String.t()}`, plus `schedules: [Schedule.t()]` for
  # scheduled trips. For added trips, the stops of each transfer are in `trip.stop_ids`.
  #
  # Responds with a 500 and `%{error: "fetch_failed"}` if fetching from the V3 API fails.
  defp schedules_by_trip(conn, trip_id) do
    response =
      case fetch_trip_schedules(trip_id) do
        {:ok,
         %{stop_ids: stop_ids, payload: %{schedules: schedules}, next_transfer: next_transfer}} ->
          {:ok,
           %{
             type: :schedules,
             schedules: schedules,
             transfers: build_transfers(next_transfer, stop_ids, &fetch_trip_schedules/1)
           }}

        {:error, :no_schedules} ->
          fetch_added_trip_stop_ids(trip_id)

        {:error, _} = error ->
          error
      end

    case response do
      {:ok, response} ->
        json(conn, response)

      {:error, reason} ->
        Logger.warning(
          "#{__MODULE__} trip schedule fetch failed trip_id=#{trip_id} reason=#{inspect(reason)}"
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "fetch_failed"})
    end
  end

  # Returns schedules for a set of stops.
  #
  # Parameters:
  #
  # * `stop_ids` : Comma-separated stop IDs. Child stops are resolved to their parent stations
  # * `date_time` : The time to get schedules around, schedules more than an hour before this are
  #   removed, except for commuter rail, ferry, and the last schedule of each route and direction
  # * `timeout` : (optional) Timeout in milliseconds for fetching multiple stops in parallel.
  #   Defaults to 5000
  #
  # Responds with `%{schedules: [Schedule.t()], trips: %{String.t() => Trip.t()}}`.
  #
  # Responds with a 500 and `%{error: "fetch_failed"}` if fetching from the V3 API fails.
  defp schedules_by_stops(conn, stop_ids_concat, date_time_string, params) do
    if stop_ids_concat == "" do
      json(conn, %{schedules: [], trips: %{}})
    else
      fetch_schedules_and_combine_data(conn, stop_ids_concat, date_time_string, params)
    end
  end

  @spec fetch_trip_schedules(String.t()) ::
          {:ok, transfer_step()} | {:error, :no_schedules} | {:error, term()}
  defp fetch_trip_schedules(trip_id) do
    case Repository.schedules(
           filter: [trip: trip_id],
           include: [trip: :from_trip_transfers],
           sort: {:stop_sequence, :asc}
         ) do
      {:ok, %{data: [_ | _] = schedules, included: %{trips: trips, transfers: transfers}}} ->
        trip = Map.get(trips, trip_id, %MBTAV3API.Trip{id: trip_id})

        {:ok,
         %{
           trip: trip,
           stop_ids: Enum.map(schedules, & &1.stop_id),
           payload: %{schedules: schedules},
           next_transfer: in_seat_transfer(trip, transfers)
         }}

      {:ok, %{data: []}} ->
        {:error, :no_schedules}

      {:error, _} = error ->
        error
    end
  end

  # Added trips have no schedules, so fall back to the stops (and transfers) of the
  # representative trip for the added trip's route pattern
  @spec fetch_added_trip_stop_ids(String.t()) :: {:ok, map()} | {:error, term()}
  defp fetch_added_trip_stop_ids(trip_id) do
    case Repository.trips(
           filter: [id: trip_id],
           include: [route_pattern: [representative_trip: [:stops, :from_trip_transfers]]],
           fields: [stop: []]
         ) do
      {:ok, response} -> {:ok, added_trip_response(response)}
      {:error, _} = error -> error
    end
  end

  defp added_trip_response(%{data: data, included: included}) do
    with [%MBTAV3API.Trip{route_pattern_id: pattern_id}] when not is_nil(pattern_id) <- data,
         %RoutePattern{representative_trip_id: representative_trip_id} <-
           Map.get(included.route_patterns, pattern_id),
         %MBTAV3API.Trip{stop_ids: stop_ids} = representative_trip when not is_nil(stop_ids) <-
           Map.get(included.trips, representative_trip_id) do
      %{
        type: :stop_ids,
        stop_ids: stop_ids,
        transfers:
          build_transfers(
            in_seat_transfer(representative_trip, included.transfers),
            stop_ids,
            &fetch_trip_stop_ids/1
          )
      }
    else
      _ -> %{type: :unknown}
    end
  end

  @spec fetch_trip_stop_ids(String.t()) :: {:ok, transfer_step()} | {:error, term()}
  defp fetch_trip_stop_ids(trip_id) do
    case Repository.trips(
           filter: [id: trip_id],
           include: [:stops, :from_trip_transfers],
           fields: [stop: []]
         ) do
      {:ok,
       %{
         data: [%MBTAV3API.Trip{stop_ids: stop_ids} = trip],
         included: %{transfers: transfers}
       }}
      when not is_nil(stop_ids) ->
        {:ok,
         %{
           trip: trip,
           stop_ids: stop_ids,
           payload: %{},
           next_transfer: in_seat_transfer(trip, transfers)
         }}

      {:ok, _} ->
        {:error, :no_stop_ids}

      {:error, _} = error ->
        error
    end
  end

  @spec in_seat_transfer(MBTAV3API.Trip.t(), JsonApi.Object.transfer_map()) :: Transfer.t() | nil
  defp in_seat_transfer(%MBTAV3API.Trip{id: trip_id}, transfers) do
    transfers
    |> Map.values()
    |> Enum.find(&match?(%Transfer{transfer_type: :in_seat, from_trip_id: ^trip_id}, &1))
  end

  # Follows the chain of in-seat transfers starting from `first_transfer`, stopping when:
  # - there are no more in-seat transfers
  # - a trip has the same stop list as any earlier trip in the chain (that trip is included,
  #   so riders who boarded partway through a loop can see the rest of their ride)
  # - @max_transfers trips have been added
  # - fetching the next trip fails
  @spec build_transfers(
          Transfer.t() | nil,
          [String.t()],
          (String.t() -> {:ok, transfer_step()} | {:error, term()})
        ) :: [map()]
  def build_transfers(first_transfer, first_stop_ids, fetch_fn) do
    do_build_transfers(first_transfer, MapSet.new([first_stop_ids]), fetch_fn, @max_transfers)
  end

  defp do_build_transfers(nil, _seen_stop_lists, _fetch_fn, _remaining), do: []

  defp do_build_transfers(_transfer, _seen_stop_lists, _fetch_fn, 0), do: []

  defp do_build_transfers(
         %Transfer{to_trip_id: to_trip_id, to_stop_id: to_stop_id},
         seen_stop_lists,
         fetch_fn,
         remaining
       ) do
    case fetch_fn.(to_trip_id) do
      {:ok, step} ->
        transfer = Map.merge(%{trip: step.trip, transfer_stop_id: to_stop_id}, step.payload)

        rest =
          if MapSet.member?(seen_stop_lists, step.stop_ids) do
            []
          else
            do_build_transfers(
              step.next_transfer,
              MapSet.put(seen_stop_lists, step.stop_ids),
              fetch_fn,
              remaining - 1
            )
          end

        [transfer | rest]

      {:error, reason} ->
        Logger.warning(
          "#{__MODULE__} transfer trip fetch failed trip_id=#{to_trip_id} reason=#{inspect(reason)}"
        )

        []
    end
  end

  @spec get_filter(String.t(), Date.t()) :: [JsonApi.Params.filter_param()]
  defp get_filter(stop_id, service_date) do
    [stop: stop_id, date: service_date]
  end

  defp fetch_schedules_and_combine_data(conn, stop_ids_concat, date_time_string, params) do
    stop_ids = String.split(stop_ids_concat, ",")

    date_time = Util.DateTime.parse_datetime!(date_time_string)
    global_stops = GlobalDataCache.get_data().stops

    parent_stop_ids =
      stop_ids
      |> Enum.map(&Stop.parent_id_if_exists(&1, global_stops))
      |> Enum.uniq()

    parallel_timeout = String.to_integer(Map.get(params, "timeout", "5000"))

    log_prefix =
      "#{__MODULE__} fetch_schedules_parallel given_stop_count=#{Enum.count(stop_ids)} resolved_stop_count=#{Enum.count(parent_stop_ids)} "

    handle_general_schedule_fetch(
      conn,
      parent_stop_ids,
      date_time,
      parallel_timeout,
      log_prefix
    )
  end

  defp handle_general_schedule_fetch(
         conn,
         parent_stop_ids,
         date_time,
         parallel_timeout,
         log_prefix
       ) do
    filters =
      parent_stop_ids
      |> Enum.map(&get_filter(&1, Util.DateTime.datetime_to_gtfs(date_time)))

    {time_in_us, data} =
      :timer.tc(fn ->
        case filters do
          [filter] -> fetch_schedules(filter, date_time)
          filters -> fetch_schedules_parallel(filters, date_time, parallel_timeout, log_prefix)
        end
      end)

    Logger.info(
      "#{__MODULE__} schedule request parent_stop_ids_count=#{Enum.count(parent_stop_ids)} date_time=#{date_time} duration_ms=#{time_in_us / 1000}"
    )

    case data do
      :error ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "fetch_failed"})

      data ->
        json(conn, data)
    end
  end

  @spec fetch_schedules_parallel(
          [[JsonApi.Params.filter_param()]],
          DateTime.t(),
          integer(),
          String.t()
        ) ::
          %{schedules: [Schedule.t()], trips: JsonApi.Object.trip_map()} | :error
  defp fetch_schedules_parallel(filters, date_time, timeout, log_prefix) do
    metadata = Logger.metadata()

    result =
      filters
      |> Task.async_stream(
        fn filter_params ->
          Logger.metadata(metadata)
          {filter_params, fetch_schedules(filter_params, date_time)}
        end,
        ordered: false,
        max_concurrency: 10,
        timeout: timeout
      )
      |> Enum.reduce_while(%{schedules: [], trips: %{}}, fn result, acc ->
        case result do
          {:ok, {_params, %{schedules: schedules, trips: trips}}} ->
            {:cont, %{schedules: acc.schedules ++ schedules, trips: Map.merge(acc.trips, trips)}}

          {_result_type, {params, _response}} ->
            Logger.warning(
              "#{__MODULE__} skipped returning schedules due to error. params=#{inspect(params)}"
            )

            {:halt, :error}
        end
      end)

    Logger.info("#{log_prefix} success")
    result
  catch
    :exit, {:timeout, _} ->
      Logger.warning("#{log_prefix} timeout timeout=#{timeout}")
      :error
  end

  @spec fetch_schedules([JsonApi.Params.filter_param()], DateTime.t()) ::
          %{schedules: [Schedule.t()], trips: JsonApi.Object.trip_map()}
          | :error
  defp fetch_schedules(filter, date_time) do
    case Repository.schedules(filter: filter, include: :trip) do
      {:ok, %{data: schedules, included: %{trips: trips}}} ->
        schedules
        |> Enum.flat_map(&Schedule.expand_added_routes/1)
        |> filter_past_schedules(trips, date_time)

      _ ->
        :error
    end
  end

  @spec last_schedule_grouping(Schedule.t(), MBTAV3API.Trip.t() | nil) ::
          {String.t(), integer() | nil}
  defp last_schedule_grouping(schedule, nil), do: {schedule.route_id, nil}
  defp last_schedule_grouping(schedule, trip), do: {schedule.route_id, trip.direction_id}

  @spec compare_schedule_time(Schedule.t() | DateTime.t(), DateTime.t()) :: boolean()
  defp compare_schedule_time(%Schedule{departure_time: nil, arrival_time: nil}, _date_time),
    do: true

  defp compare_schedule_time(
         %Schedule{departure_time: nil, arrival_time: arrival_time},
         date_time
       ),
       do: compare_schedule_time(arrival_time, date_time)

  defp compare_schedule_time(%Schedule{departure_time: departure_time}, date_time),
    do: compare_schedule_time(departure_time, date_time)

  defp compare_schedule_time(schedule_time, date_time),
    do: DateTime.compare(schedule_time, DateTime.add(date_time, -1, :hour)) != :lt

  @spec filter_past_schedules([Schedule.t()], JsonApi.Object.trip_map(), DateTime.t()) ::
          %{schedules: [Schedule.t()], trips: JsonApi.Object.trip_map()}
  defp filter_past_schedules(schedules, trips, date_time) do
    global_data = GlobalDataCache.get_data()

    last_schedule_ids =
      schedules
      |> Enum.group_by(&last_schedule_grouping(&1, Map.get(trips, &1.trip_id)))
      |> Enum.map(fn {_grouping, schedules} -> List.last(schedules) end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.map(& &1.id)

    relevant_schedules =
      Enum.filter(schedules, fn schedule ->
        route = global_data.routes[schedule.route_id]

        if route == nil do
          Logger.warning(
            "#{__MODULE__} global data is missing route #{schedule.route_id} for schedule id=#{schedule.id} stop_id=#{schedule.stop_id} trip_id=#{schedule.trip_id}"
          )
        end

        is_nil(route) or route.type in [:commuter_rail, :ferry] or
          schedule.id in last_schedule_ids or
          compare_schedule_time(schedule, date_time)
      end)

    relevant_trips = Map.take(trips, Enum.map(relevant_schedules, & &1.trip_id))

    %{schedules: relevant_schedules, trips: relevant_trips}
  end
end
