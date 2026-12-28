defmodule MBTAV3API.Line do
  use MBTAV3API.JsonApi.Object

  @type t :: %__MODULE__{
          id: String.t(),
          color: String.t(),
          long_name: String.t(),
          short_name: String.t(),
          sort_order: integer(),
          text_color: String.t()
        }

  @derive Jason.Encoder
  defstruct [
    :id,
    :color,
    :long_name,
    :short_name,
    :sort_order,
    :text_color
  ]

  @impl JsonApi.Object
  def fields do
    [
      :color,
      :long_name,
      :short_name,
      :sort_order,
      :text_color
    ]
  end

  @line_routes %{
    "line-Green" => ~w(Green-B Green-C Green-D Green-E),
    "line-SLWaterfront" => ~w(741 742 743 746),
    "line-SLWashington" => ~w(749 751)
  }

  @route_to_line for {line, routes} <- @line_routes, route <- routes, into: %{}, do: {route, line}

  @sl_waterfront_routes MapSet.new(@line_routes["line-SLWaterfront"])
  @sl_washington_routes MapSet.new(@line_routes["line-SLWashington"])
  @gl_routes MapSet.new(@line_routes["line-Green"])

  @impl JsonApi.Object
  def includes, do: %{}

  @spec parse!(JsonApi.Item.t()) :: t()
  def parse!(%JsonApi.Item{} = item) do
    %__MODULE__{
      id: item.id,
      color: item.attributes["color"],
      long_name: item.attributes["long_name"],
      short_name: item.attributes["short_name"],
      sort_order: item.attributes["sort_order"],
      text_color: item.attributes["text_color"]
    }
  end

  def silver_line?(route_id) do
    MapSet.member?(@sl_waterfront_routes, route_id) or
      MapSet.member?(@sl_washington_routes, route_id)
  end

  def green_line?(route_id) do
    MapSet.member?(@gl_routes, route_id)
  end

  def gl_routes, do: @gl_routes
  def sl_waterfront_routes, do: @sl_waterfront_routes
  def sl_washington_routes, do: @sl_washington_routes

  def line_member?(route_id) do
    silver_line?(route_id) or green_line?(route_id)
  end

  def route_to_line, do: @route_to_line
end
