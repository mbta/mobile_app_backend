defmodule MobileAppBackend.MapFriendlyRouteShape do
  @doc """
  A shape for display on a map. Contains the full shape for a route pattern
  and the segments of that route pattern that can be safely rendered without overlapping
  other route shapes on the map. Transfer shapes use the same route grouping and shape
  format and are nested under the route shape from which an in-seat transfer is possible.
  """
  alias MBTAV3API.Route
  alias MBTAV3API.RoutePattern
  alias MBTAV3API.Shape
  alias MBTAV3API.Stop
  alias MBTAV3API.Trip
  alias MobileAppBackend.RouteSegment

  @type t :: %__MODULE__{
          source_route_pattern_id: RoutePattern.id() | nil,
          source_route_id: Route.id(),
          direction_id: 0 | 1,
          route_segments: [RouteSegment.t()],
          shape: Shape.t(),
          transfer_shapes: [%{route_id: Route.id(), route_shapes: [t()]}]
        }

  @derive Jason.Encoder
  defstruct [
    :source_route_pattern_id,
    :source_route_id,
    :direction_id,
    :route_segments,
    :shape,
    transfer_shapes: []
  ]

  @spec from_segments(
          [RouteSegment.t()],
          %{RoutePattern.id() => RoutePattern.t()},
          %{Trip.id() => Trip.t()},
          %{Shape.id() => Shape.t()},
          %{Trip.id() => [MBTAV3API.Transfer.transfer_context()]}
        ) :: [t()]
  @doc """
  Group a list of route segments by their source route pattern and include the associated
  route shape. Returned in ascending route pattern sort order.
  """
  def from_segments(
        all_segments,
        route_patterns_by_id,
        trips_by_id,
        shapes_by_id,
        transfers_by_trip \\ %{}
      ) do
    all_segments
    |> Enum.group_by(&{&1.source_route_pattern_id, &1.source_route_id})
    |> Enum.sort_by(fn {{source_route_pattern_id, _route_id}, _segments} ->
      Map.fetch!(route_patterns_by_id, source_route_pattern_id).sort_order
    end)
    |> Enum.map(fn {{source_route_pattern_id, source_route_id}, route_segments} ->
      direction_id = Map.fetch!(route_patterns_by_id, source_route_pattern_id).direction_id
      trip_id = Map.fetch!(route_patterns_by_id, source_route_pattern_id).representative_trip_id
      shape_id = Map.fetch!(trips_by_id, trip_id).shape_id
      shape = Map.fetch!(shapes_by_id, shape_id)
      transfer_shapes = Map.get(transfers_by_trip, trip_id, []) |> group_transfer_shapes()

      %__MODULE__{
        source_route_pattern_id: source_route_pattern_id,
        source_route_id: source_route_id,
        direction_id: direction_id,
        route_segments: route_segments,
        shape: shape,
        transfer_shapes: transfer_shapes
      }
    end)
  end

  @spec group_transfer_shapes([MBTAV3API.Transfer.transfer_context()]) :: [
          %{route_id: Route.id(), route_shapes: [t()]}
        ]
  defp group_transfer_shapes(transfers) do
    transfers
    |> Enum.uniq_by(& &1.trip.route_id)
    |> Enum.map(fn %{trip: %{route_id: route_id}} ->
      %{
        route_id: route_id,
        route_shapes:
          transfers
          |> Enum.filter(&(&1.trip.route_id == route_id))
          |> Enum.map(&transfer_shape/1)
      }
    end)
  end

  defp transfer_shape(%{trip: trip, shape: shape, stops_by_id: stops_by_id}) do
    stop_ids =
      (trip.stop_ids || [])
      |> Enum.map(&Map.get(stops_by_id, &1))
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&Stop.parent_if_exists(&1, stops_by_id).id)

    route_segments =
      case stop_ids do
        [] ->
          []

        stop_ids ->
          [
            %RouteSegment{
              id: "#{List.first(stop_ids)}-#{List.last(stop_ids)}",
              source_route_pattern_id: trip.route_pattern_id,
              source_route_id: trip.route_id,
              stop_ids: stop_ids
            }
          ]
      end

    %__MODULE__{
      source_route_pattern_id: trip.route_pattern_id,
      source_route_id: trip.route_id,
      direction_id: trip.direction_id,
      route_segments: route_segments,
      shape: shape
    }
  end
end
