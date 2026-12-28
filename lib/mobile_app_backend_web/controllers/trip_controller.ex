defmodule MobileAppBackendWeb.TripController do
  alias MBTAV3API.Repository
  alias MBTAV3API.Trip
  alias MobileAppBackendWeb.ShapesController
  use MobileAppBackendWeb, :controller

  def trip(conn, %{"trip_id" => trip_id}) do
    {:ok,
     %{
       data: trips,
       included: %{route_patterns: route_patterns, trips: included_trips}
     }} =
      Repository.trips(
        filter: [id: trip_id],
        include: [:stops, [route_pattern: [representative_trip: :stops]]],
        fields: [stop: []]
      )

    if Enum.empty?(trips) do
      conn
      |> put_status(:not_found)
      |> json(%{message: "Trip not found: #{trip_id}"})
    else
      [trip] = trips

      stop_ids = get_stop_ids(trip, route_patterns, included_trips)

      json(conn, %{
        trip: Map.put(trip, :stop_ids, stop_ids)
      })
    end
  end

  def map(conn, %{"trip_id" => trip_id}) do
    case get_trip_shape_data(trip_id) do
      {:ok, data} ->
        json(conn, get_map_shapes(data))

      {:not_found, message} ->
        conn
        |> put_status(:not_found)
        |> json(%{message: message})
    end
  end

  def map_friendly(conn, %{"trip_id" => trip_ids}) do
    trip_ids
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Task.async_stream(&get_map_friendly_trip_data/1, ordered: true, timeout: :infinity)
    |> Enum.reduce_while({:ok, []}, fn
      {:ok, {:ok, data}}, {:ok, acc} -> {:cont, {:ok, [data | acc]}}
      {:ok, {:not_found, message}}, _acc -> {:halt, {:not_found, message}}
    end)
    |> case do
      {:ok, []} ->
        conn
        |> put_status(:not_found)
        |> json(%{message: "Trip not found: #{trip_ids}"})

      {:ok, data} ->
        json(conn, get_map_friendly_shapes(Enum.reverse(data)))

      {:not_found, message} ->
        conn
        |> put_status(:not_found)
        |> json(%{message: message})
    end
  end

  defp get_map_friendly_trip_data(trip_id) do
    case get_trip_shape_data(trip_id) do
      {:ok, %{trip: %Trip{route_pattern_id: nil}}} ->
        {:not_found, "Missing route pattern for trip #{trip_id}"}

      result ->
        result
    end
  end

  defp get_stop_ids(trip, route_patterns, included_trips) do
    if Enum.empty?(trip.stop_ids) do
      # Fall back to stops on the representative trip
      resolve_representative_trip_stops(trip, route_patterns, included_trips)
    else
      trip.stop_ids
    end
  end

  defp resolve_representative_trip_stops(
         %{route_pattern_id: route_pattern_id} = _trip,
         route_patterns,
         included_trips
       )
       when is_map_key(route_patterns, route_pattern_id) do
    route_pattern = Map.fetch!(route_patterns, route_pattern_id)

    representative_trip = Map.get(included_trips, route_pattern.representative_trip_id)
    if is_nil(representative_trip), do: [], else: representative_trip.stop_ids
  end

  defp resolve_representative_trip_stops(_trip, _route_patterns, _included_trips) do
    []
  end

  defp get_trip_shape_data(trip_id) do
    {:ok,
     %{
       data: trips,
       included: %{
         shapes: shapes_by_id,
         stops: stops_by_id,
         route_patterns: route_patterns,
         routes: included_routes,
         trips: included_trips
       }
     }} =
      Repository.trips(
        filter: [id: trip_id],
        include: [
          :shape,
          :stops,
          [route_pattern: [route: [], representative_trip: [:shape, :stops]]]
        ],
        fields: [stop: []]
      )

    if Enum.empty?(trips) do
      {:not_found, "Trip not found: #{trip_id}"}
    else
      [trip] = trips

      {:ok,
       %{
         trip: trip,
         shapes_by_id: shapes_by_id,
         stops_by_id: stops_by_id,
         route_patterns: route_patterns,
         included_routes: included_routes,
         included_trips: included_trips
       }}
    end
  end

  defp get_map_shapes(%{
         trip: trip,
         shapes_by_id: shapes_by_id,
         route_patterns: route_patterns,
         included_trips: included_trips
       }) do
    stop_ids = get_stop_ids(trip, route_patterns, included_trips)

    %{
      shape_with_stops: %{
        route_id: trip.route_id,
        route_pattern_id: trip.route_pattern_id,
        direction_id: trip.direction_id,
        stop_ids: stop_ids,
        shape: Map.get(shapes_by_id, trip.shape_id)
      }
    }
  end

  defp get_map_friendly_shapes(trip_data) do
    initial = %{
      route_patterns: [],
      routes_by_id: %{},
      trips_by_id: %{},
      shapes_by_id: %{},
      stops_by_id: %{}
    }

    combined = Enum.reduce(trip_data, initial, &merge_trip_shape_data/2)

    %{
      map_friendly_route_shapes:
        combined
        |> Map.update!(
          :route_patterns,
          &(&1 |> Enum.reverse() |> Enum.uniq_by(fn rp -> rp.id end))
        )
        |> ShapesController.map_friendly_route_shapes()
    }
  end

  defp merge_trip_shape_data(
         %{
           trip: trip,
           shapes_by_id: shapes_by_id,
           stops_by_id: stops_by_id,
           route_patterns: route_patterns,
           included_routes: included_routes,
           included_trips: included_trips
         },
         acc
       ) do
    %{
      route_patterns: [Map.fetch!(route_patterns, trip.route_pattern_id) | acc.route_patterns],
      routes_by_id: Map.merge(acc.routes_by_id, included_routes),
      trips_by_id: acc.trips_by_id |> Map.put(trip.id, trip) |> Map.merge(included_trips),
      shapes_by_id: Map.merge(acc.shapes_by_id, shapes_by_id),
      stops_by_id: Map.merge(acc.stops_by_id, stops_by_id)
    }
  end
end
