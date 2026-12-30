defmodule MobileAppBackendWeb.StopController do
  require Logger
  alias MBTAV3API.Repository
  alias MBTAV3API.Transfer
  alias MobileAppBackendWeb.ShapesController
  use MobileAppBackendWeb, :controller

  def map(conn, %{"stop_id" => stop_id}) do
    shapes_data =
      stop_id
      |> fetch_shape_data_for_map()
      |> ShapesController.map_friendly_route_shapes()

    json(conn, %{
      map_friendly_route_shapes: shapes_data,
      child_stops: fetch_child_stops(stop_id)
    })
  end

  defp fetch_child_stops(stop_id) do
    {:ok, %{included: %{stops: child_stops}}} =
      Repository.stops(
        filter: [id: stop_id],
        include: [:child_stops]
      )

    # Generic nodes often don't contain coordinates, but the frontend expects
    # all stops to have coordinates, and we have no use for them, so they're removed.
    {time_in_us, result} =
      :timer.tc(fn ->
        child_stops
        |> Enum.filter(fn {_, stop} -> stop.location_type != :generic_node end)
        |> Enum.into(%{})
      end)

    Logger.info(
      "#{__MODULE__} unfiltered_child_stops_count=#{Enum.count(child_stops)} filtered_child_stops_count=#{Enum.count(result)} duration_ms=#{time_in_us / 1000}"
    )

    result
  end

  defp fetch_shape_data_for_map(stop_id) do
    {:ok,
     %{
       data: patterns,
       included: %{
         routes: routes_by_id,
         shapes: shapes_by_id,
         stops: stops_by_id,
         trips: trips_by_id,
         transfers: transfers_by_id
       }
     }} =
      Repository.route_patterns(
        filter: [stop: [stop_id]],
        include: [
          :route,
          representative_trip: [
            :shape,
            :from_trip_transfers,
            stops: :parent_station
          ]
        ]
      )

    transfers_by_trip =
      Enum.reduce(patterns, %{}, fn pattern, acc ->
        with representative_trip when not is_nil(representative_trip) <-
               trips_by_id[pattern.representative_trip_id],
             trip_id = representative_trip.id,
             transfer_for_trip when not is_nil(transfer_for_trip) <-
               Transfer.in_seat_transfer(representative_trip, transfers_by_id) do
          Map.put(
            acc,
            trip_id,
            Transfer.build_transfers(
              transfer_for_trip,
              representative_trip.stop_ids || [],
              &fetch_transfer_shapes/1
            )
          )
        else
          _ -> acc
        end
      end)

    Logger.info(
      "#{__MODULE__} route_patterns_count=#{Enum.count(patterns)} routes_count=#{Enum.count(routes_by_id)} trips_count=#{Enum.count(trips_by_id)} shapes_count=#{Enum.count(shapes_by_id)} stops_count=#{Enum.count(stops_by_id)}"
    )

    %{
      route_patterns: patterns,
      routes_by_id: routes_by_id,
      trips_by_id: trips_by_id,
      shapes_by_id: shapes_by_id,
      stops_by_id: stops_by_id,
      transfers_by_trip: transfers_by_trip
    }
  end

  @spec fetch_transfer_shapes(String.t()) :: {:ok, Transfer.transfer_step()} | {:error, term()}
  defp fetch_transfer_shapes(trip_id) do
    case Repository.trips(
           filter: [id: trip_id],
           include: [:shape, :from_trip_transfers, stops: :parent_station],
           fields: [stop: []]
         ) do
      {:ok,
       %{
         data: [%MBTAV3API.Trip{stop_ids: stop_ids} = trip],
         included: %{shapes: shapes, stops: stops_by_id, transfers: transfers}
       }} ->
        {:ok,
         %{
           trip: trip,
           stop_ids: stop_ids || [],
           payload: %{
             shape: Map.get(shapes, trip.shape_id),
             stops_by_id: stops_by_id
           },
           next_transfer: Transfer.in_seat_transfer(trip, transfers)
         }}

      {:ok, %{data: []}} ->
        {:error, :trip_not_found}

      {:error, _} = error ->
        error
    end
  end
end
