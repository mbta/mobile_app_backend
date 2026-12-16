defmodule MBTAV3API.Transfer do
  use MBTAV3API.JsonApi.Object
  require Util

  @type t :: %__MODULE__{
          id: String.t(),
          transfer_type: transfer_type(),
          from_stop_id: String.t(),
          from_trip_id: String.t(),
          to_stop_id: String.t(),
          to_trip_id: String.t()
        }

  Util.declare_enum(
    :transfer_type,
    Util.enum_values(:index, [
      :recommended,
      :timed,
      :minimum_required,
      :not_possible,
      :in_seat,
      :re_board
    ]),
    Util.FailOnUnknown
  )

  @derive Jason.Encoder
  defstruct [
    :id,
    :transfer_type,
    :from_stop_id,
    :from_trip_id,
    :to_stop_id,
    :to_trip_id
  ]

  def fields, do: [:transfer_type]

  def includes do
    %{
      from_stop: MBTAV3API.Stop,
      to_stop: MBTAV3API.Stop,
      from_trip: MBTAV3API.Trip,
      to_trip: MBTAV3API.Trip
    }
  end

  @spec parse!(JsonApi.Item.t()) :: t()
  def parse!(%JsonApi.Item{} = item) do
    %__MODULE__{
      id: item.id,
      transfer_type: parse_transfer_type!(item.attributes["transfer_type"]),
      from_stop_id: JsonApi.Object.get_one_id(item.relationships["from_stop"]),
      from_trip_id: JsonApi.Object.get_one_id(item.relationships["from_trip"]),
      to_stop_id: JsonApi.Object.get_one_id(item.relationships["to_stop"]),
      to_trip_id: JsonApi.Object.get_one_id(item.relationships["to_trip"])
    }
  end
end
