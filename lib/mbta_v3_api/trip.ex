defmodule MBTAV3API.Trip do
  use MBTAV3API.JsonApi.Object, renames: %{revenue_status: :revenue}

  @type t :: %__MODULE__{
          id: String.t(),
          direction_id: 0 | 1,
          headsign: String.t(),
          revenue: boolean(),
          from_trip_transfer_ids: [String.t()] | nil,
          route_id: String.t(),
          route_pattern_id: String.t(),
          shape_id: String.t(),
          stop_ids: [String.t()] | nil
        }

  @derive {Jason.Encoder, except: [:from_trip_transfer_ids]}
  defstruct [
    :id,
    :direction_id,
    :headsign,
    :revenue,
    :from_trip_transfer_ids,
    :route_id,
    :route_pattern_id,
    :shape_id,
    :stop_ids
  ]

  def fields, do: [:direction_id, :headsign, :revenue_status]

  def includes do
    %{
      from_trip_transfers: MBTAV3API.Transfer,
      route: MBTAV3API.Route,
      route_pattern: MBTAV3API.RoutePattern,
      shape: MBTAV3API.Shape,
      stops: MBTAV3API.Stop
    }
  end

  @spec parse!(JsonApi.Item.t()) :: t()
  def parse!(%JsonApi.Item{} = item) do
    %__MODULE__{
      id: item.id,
      direction_id: item.attributes["direction_id"],
      headsign: item.attributes["headsign"],
      revenue: Util.parse_revenue_status(item.attributes["revenue_status"]),
      from_trip_transfer_ids:
        parse_from_trip_transfer_ids(item.relationships["from_trip_transfers"]),
      route_id: JsonApi.Object.get_one_id(item.relationships["route"]),
      route_pattern_id: JsonApi.Object.get_one_id(item.relationships["route_pattern"]),
      shape_id: JsonApi.Object.get_one_id(item.relationships["shape"]),
      stop_ids: JsonApi.Object.get_many_ids(item.relationships["stops"])
    }
  end

  # When from_trip_transfers isn't included, the V3 API returns a single placeholder reference
  # (with the trip's own ID) instead of a list, so the transfer IDs are only known when included
  defp parse_from_trip_transfer_ids(references) when is_list(references),
    do: JsonApi.Object.get_many_ids(references)

  defp parse_from_trip_transfer_ids(_), do: nil
end
