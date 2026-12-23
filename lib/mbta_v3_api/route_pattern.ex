defmodule MBTAV3API.RoutePattern do
  require Logger
  alias MBTAV3API.{Line, Route, Trip}
  alias MobileAppBackend.GlobalDataCache
  use MBTAV3API.JsonApi.Object
  require Util

  @type t :: %__MODULE__{
          id: String.t(),
          canonical: boolean(),
          direction_id: 0 | 1,
          name: String.t(),
          sort_order: integer(),
          typicality: typicality(),
          representative_trip_id: String.t(),
          route_id: String.t()
        }

  @typedoc """
  Denotes how common a route pattern is.

  Deviations are usually more common than atypical patterns.
  Atypical patterns generally run at specific times, like in early mornings or on school days.
  Diversions include planned detours, bus shuttles, and snow routes.
  Canonical-only patterns are, at least in theory, not scheduled to take place at any time.

  See the `route_pattern_typicality` docs in the [MBTA GTFS documentation](https://github.com/mbta/gtfs-documentation/blob/7146d103ba0d3894b17f34175abc78ac2a925bd7/reference/gtfs.md#route_patternstxt).
  """
  Util.declare_enum(
    :typicality,
    Util.enum_values(:index, [nil, :typical, :deviation, :atypical, :diversion, :canonical_only]),
    nil
  )

  @derive Jason.Encoder
  defstruct [
    :id,
    :canonical,
    :direction_id,
    :name,
    :sort_order,
    :typicality,
    :representative_trip_id,
    :route_id
  ]

  @impl JsonApi.Object
  def fields, do: [:canonical, :direction_id, :name, :sort_order, :typicality]

  @impl JsonApi.Object
  def includes, do: %{representative_trip: MBTAV3API.Trip, route: MBTAV3API.Route}

  @spec parse!(JsonApi.Item.t()) :: t()
  def parse!(%JsonApi.Item{} = item) do
    %__MODULE__{
      id: item.id,
      canonical: item.attributes["canonical"],
      direction_id: item.attributes["direction_id"],
      name: item.attributes["name"],
      sort_order: item.attributes["sort_order"],
      typicality: parse_typicality(item.attributes["typicality"]),
      representative_trip_id:
        JsonApi.Object.get_one_id(item.relationships["representative_trip"]),
      route_id: JsonApi.Object.get_one_id(item.relationships["route"])
    }
  end

  @spec get_pattern_ids_by_stop([t()], JsonApi.Object.trip_map(), MapSet.t(String.t()) | nil) ::
          %{String.t() => [String.t()]}
  def get_pattern_ids_by_stop(route_patterns, trips, filter_stop_ids \\ nil) do
    route_patterns
    |> Enum.flat_map(fn
      %__MODULE__{
        id: route_pattern_id,
        representative_trip_id: trip_id
      } ->
        %Trip{stop_ids: trip_stop_ids} = trips[trip_id]

        trip_stop_ids
        |> Enum.filter(&(filter_stop_ids == nil || MapSet.member?(filter_stop_ids, &1)))
        |> Enum.map(&%{stop_id: &1, route_pattern_id: route_pattern_id})
    end)
    |> Enum.group_by(& &1.stop_id, & &1.route_pattern_id)
  end

  @spec canonical_or_most_typical_per_route([t()]) :: [t()]
  @doc """
  Filter the list of route patterns to include only the canonical or most typical patterns for each route.
  Where there are multiple canonical patterns, returns the canonical patterns.
  When there are no canonical route patterns for a route, returns the ones with the lowest typicality.
  """
  def canonical_or_most_typical_per_route(route_patterns) do
    route_patterns
    |> Enum.group_by(& &1.route_id)
    |> Enum.flat_map(fn {_route_id, patterns} -> canonical_or_most_typical(patterns) end)
  end

  @spec canonical_or_most_typical([t()]) :: [t()]
  # Filter the list of route patterns to include only the canonical or most typical patterns
  def canonical_or_most_typical(route_patterns) do
    canonical_patterns = Enum.filter(route_patterns, & &1.canonical)

    case canonical_patterns do
      [] -> most_typical(route_patterns)
      canonical_patterns -> canonical_patterns
    end
  end

  @spec most_typical([t()]) :: [t()]
  @doc """
  Filter the list of route patterns to the ones with the lowest typicality (ignoring undefined)
  """
  def most_typical([_first | _rest] = route_patterns) do
    route_patterns_asc =
      route_patterns
      |> Enum.reject(&is_nil(&1.typicality))
      |> Enum.sort_by(&serialize_typicality!(&1.typicality))

    [%{typicality: lowest_typicality} | _rest] = route_patterns_asc

    Enum.take_while(route_patterns_asc, &(&1.typicality == lowest_typicality))
  end

  def most_typical([]), do: []

  @spec get_route_map([t()]) :: %{String.t() => MBTAV3API.Route.t()}
  def get_route_map(route_patterns) do
    route_patterns
    |> Enum.map(& &1.route)
    |> Map.new(&{&1.id, &1})
  end

  @spec get_relevant_patterns(
          Route.id() | Line.id() | nil,
          String.t() | nil,
          integer() | nil,
          GlobalDataCache.data()
        ) :: [t()]
  def get_relevant_patterns(route_or_line_id, stop_id, direction_id, global_data) do
    global_data.route_patterns
    |> Stream.map(fn {_, pattern} -> pattern end)
    |> Enum.filter(fn pattern ->
      match_pattern_route_or_line?(pattern, route_or_line_id, global_data) and
        match_pattern_stop?(pattern, stop_id, global_data) and
        match_pattern_direction?(pattern, direction_id)
    end)
  end

  @doc """
    Get the child stop Ids for a given route pattern based on its representative trip.
  """
  @spec get_child_stop_ids(t(), GlobalDataCache.data()) ::
          [String.t()]
  def get_child_stop_ids(pattern, global) do
    case global.trips[pattern.representative_trip_id] do
      %Trip{} = trip -> trip.stop_ids
      _ -> []
    end
  end

  @doc """
  Get the ids given a list of route patterns.
  """
  @spec ids([t()]) :: [String.t()]
  def ids(list) do
    for %__MODULE__{id: id} <- list, do: id
  end

  defp match_pattern_route_or_line?(
         %__MODULE__{route_id: pattern_route_id},
         route_id,
         global
       ) do
    route_id == nil or pattern_route_id == route_id or
      global.routes[pattern_route_id].line_id == route_id
  end

  defp match_pattern_stop?(
         %__MODULE__{representative_trip_id: representative_trip_id},
         stop_id,
         global
       ) do
    stop_id == nil or
      with trip_id when is_binary(trip_id) <- representative_trip_id,
           %Trip{} = trip <- global.trips[trip_id] do
        trip.stop_ids
      else
        _ -> []
      end
      |> Enum.any?(fn stop ->
        stop == stop_id or
          case global.stops[stop_id] do
            nil ->
              Logger.warning("RoutePattern: stop_id not found in global data: stop_id=#{stop_id}")
              false

            stop_obj ->
              stop in (stop_obj.child_stop_ids || [])
          end
      end)
  end

  defp match_pattern_direction?(%__MODULE__{direction_id: pattern_direction_id}, direction_id) do
    direction_id == nil or pattern_direction_id == direction_id
  end
end
