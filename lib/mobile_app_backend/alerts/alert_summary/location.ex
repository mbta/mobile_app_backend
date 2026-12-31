defmodule MobileAppBackend.Alerts.AlertSummary.Location do
  alias MBTAV3API.Route
  alias MobileAppBackend.Alerts.AlertSummary.Direction
  alias Util.PolymorphicJson

  defmodule DirectionToStop do
    @type t :: %__MODULE__{
            direction: Direction.t(),
            end_stop_name: String.t()
          }
    @derive PolymorphicJson
    defstruct [:direction, :end_stop_name]
  end

  defmodule SingleStop do
    @type t :: %__MODULE__{stop_name: String.t()}
    @derive PolymorphicJson
    defstruct [:stop_name]
  end

  defmodule StopToDirection do
    @type t :: %__MODULE__{
            start_stop_name: String.t(),
            direction: Direction.t()
          }
    @derive PolymorphicJson
    defstruct [:start_stop_name, :direction]
  end

  defmodule SuccessiveStops do
    @type t :: %__MODULE__{
            start_stop_name: String.t(),
            end_stop_name: String.t()
          }
    @derive PolymorphicJson
    defstruct [:start_stop_name, :end_stop_name]
  end

  defmodule WholeRoute do
    @type t :: %__MODULE__{route_label: String.t(), route_type: Route.type()}
    @derive PolymorphicJson
    defstruct [:route_label, :route_type]
  end

  defmodule AffectedStops do
    @type t :: %__MODULE__{stops: [String.t()] | nil}
    @derive PolymorphicJson
    defstruct [:stops]
  end

  defmodule SingleFacility do
    @type t :: %__MODULE__{facility_name: String.t()}
    @derive PolymorphicJson
    defstruct [:facility_name]
  end

  defmodule Omit do
    @type omit_reason ::
            :multiple_stops_for_bus
            | :stop_not_listed_for_parking
            | :combine_affected_stops_differ
            | :combine_unknown
            | :combination_with_no_route_patterns
            | :stop_not_found_in_digraph
            | :matches_title
            | :unknown

    @type t :: %__MODULE__{reason: omit_reason()}
    @derive PolymorphicJson
    defstruct [:reason]
  end

  @type t ::
          DirectionToStop.t()
          | SingleStop.t()
          | StopToDirection.t()
          | SuccessiveStops.t()
          | WholeRoute.t()
          | AffectedStops.t()
          | SingleFacility.t()
          | Omit.t()
end
