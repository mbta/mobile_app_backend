defmodule MBTAV3API.TripTest do
  use ExUnit.Case, async: true

  alias MBTAV3API.JsonApi
  alias MBTAV3API.Trip

  test "parse!/1" do
    assert %Trip{
             id: "60451275",
             direction_id: 0,
             headsign: "Wakefield Ave",
             revenue: true,
             route_pattern_id: "24-2-0",
             stop_ids: ["334", "536"]
           } ==
             Trip.parse!(%JsonApi.Item{
               id: "60451275",
               attributes: %{
                 "direction_id" => 0,
                 "headsign" => "Wakefield Ave",
                 "revenue_status" => "REVENUE"
               },
               relationships: %{
                 "route_pattern" => %JsonApi.Reference{type: "route_pattern", id: "24-2-0"},
                 "stops" => [
                   %JsonApi.Reference{type: "stop", id: "334"},
                   %JsonApi.Reference{type: "stop", id: "536"}
                 ]
               }
             })
  end

  test "parse!/1 includes from_trip_transfer_ids" do
    assert %Trip{from_trip_transfer_ids: ["transfer-1", "transfer-2"]} =
             Trip.parse!(%JsonApi.Item{
               id: "trip-1",
               attributes: %{"revenue_status" => "REVENUE"},
               relationships: %{
                 "from_trip_transfers" => [
                   %JsonApi.Reference{type: "transfer", id: "transfer-1"},
                   %JsonApi.Reference{type: "transfer", id: "transfer-2"}
                 ]
               }
             })
  end

  test "parse!/1 handles the placeholder from_trip_transfers reference when not included" do
    raw = %{
      "data" => [
        %{
          "type" => "trip",
          "id" => "80072423",
          "attributes" => %{"direction_id" => 0, "headsign" => "Riverside"},
          "relationships" => %{
            "from_trip_transfers" => %{"data" => %{"id" => "80072423", "type" => "transfer"}},
            "route" => %{"data" => %{"id" => "Green-D", "type" => "route"}}
          }
        }
      ]
    }

    assert %JsonApi.Response{
             data: [%Trip{id: "80072423", route_id: "Green-D", from_trip_transfer_ids: nil}]
           } = raw |> Jason.encode!() |> JsonApi.parse() |> JsonApi.Response.parse()
  end

  test "JSON encoding omits from_trip_transfer_ids" do
    json =
      %Trip{id: "trip-1", from_trip_transfer_ids: ["transfer-1"]}
      |> Jason.encode!()
      |> Jason.decode!()

    assert %{"id" => "trip-1"} = json
    refute Map.has_key?(json, "from_trip_transfer_ids")
  end
end
