defmodule MBTAV3API.Transfer do
  use MBTAV3API.JsonApi.Object
  require Logger
  require Util

  @type t :: %__MODULE__{
          id: String.t(),
          transfer_type: transfer_type(),
          from_stop_id: String.t(),
          from_trip_id: String.t(),
          to_stop_id: String.t(),
          to_trip_id: String.t()
        }

  @type transfer_context :: %{
          required(:trip) => MBTAV3API.Trip.t(),
          required(:transfer_stop_id) => String.t(),
          optional(atom()) => term()
        }

  @type transfer_step :: %{
          trip: MBTAV3API.Trip.t(),
          stop_ids: [String.t()],
          payload: map(),
          next_transfer: t() | nil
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

  @spec in_seat_transfer(MBTAV3API.Trip.t(), JsonApi.Object.transfer_map()) :: t() | nil
  def in_seat_transfer(%MBTAV3API.Trip{id: trip_id}, transfers) do
    transfers
    |> Map.values()
    |> Enum.find(&match?(%__MODULE__{transfer_type: :in_seat, from_trip_id: ^trip_id}, &1))
  end

  @max_transfers 5

  # Follows the chain of in-seat transfers starting from `first_transfer`, stopping when:
  # - there are no more in-seat transfers
  # - a trip has the same stop list as any earlier trip in the chain (that trip is included,
  #   so riders who boarded partway through a loop can see the rest of their ride)
  # - @max_transfers trips have been added
  # - fetching the next trip fails
  @spec build_transfers(
          t() | nil,
          [String.t()],
          (String.t() -> {:ok, transfer_step()} | {:error, term()})
        ) :: [transfer_context()]
  def build_transfers(first_transfer, first_stop_ids, fetch_fn) do
    do_build_transfers(first_transfer, MapSet.new([first_stop_ids]), fetch_fn, @max_transfers)
  end

  defp do_build_transfers(nil, _seen_stop_lists, _fetch_fn, _remaining), do: []

  defp do_build_transfers(_transfer, _seen_stop_lists, _fetch_fn, 0), do: []

  defp do_build_transfers(
         %__MODULE__{to_trip_id: to_trip_id, to_stop_id: to_stop_id},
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
end
