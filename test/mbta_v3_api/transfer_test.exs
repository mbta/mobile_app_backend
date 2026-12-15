defmodule MBTAV3API.TransferTest do
  use ExUnit.Case, async: true

  alias MBTAV3API.JsonApi
  alias MBTAV3API.Transfer

  test "parse!/1" do
    assert %Transfer{
             id: "transfer-1",
             transfer_type: :in_seat,
             from_stop_id: "stop-a",
             from_trip_id: "trip-1",
             to_stop_id: "stop-b",
             to_trip_id: "trip-2"
           } ==
             Transfer.parse!(%JsonApi.Item{
               id: "transfer-1",
               attributes: %{"transfer_type" => 4},
               relationships: %{
                 "from_stop" => %JsonApi.Reference{type: "stop", id: "stop-a"},
                 "from_trip" => %JsonApi.Reference{type: "trip", id: "trip-1"},
                 "to_stop" => %JsonApi.Reference{type: "stop", id: "stop-b"},
                 "to_trip" => %JsonApi.Reference{type: "trip", id: "trip-2"}
               }
             })
  end

  test "parse!/1 maps GTFS transfer_type values" do
    for {value, expected} <- [
          {0, :recommended},
          {1, :timed},
          {2, :minimum_required},
          {3, :not_possible},
          {4, :in_seat},
          {5, :re_board}
        ] do
      assert %Transfer{transfer_type: ^expected} =
               Transfer.parse!(%JsonApi.Item{
                 id: "transfer",
                 attributes: %{"transfer_type" => value},
                 relationships: %{}
               })
    end
  end
end
