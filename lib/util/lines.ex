defmodule Util.Lines do
  @moduledoc """
  Utility functions for special casing behavior for specific transit lines
  """
  @sl_waterfront_routes MapSet.new(["741", "742", "743", "746"])
  @sl_washington_routes MapSet.new(["751", "749"])
  @gl_routes MapSet.new(["Green-B", "Green-C", "Green-D", "Green-E"])

  @route_to_line %{
    "Green-B" => "line-Green",
    "Green-C" => "line-Green",
    "Green-D" => "line-Green",
    "Green-E" => "line-Green",
    "741" => "line-SLWaterfront",
    "742" => "line-SLWaterfront",
    "743" => "line-SLWaterfront",
    "746" => "line-SLWaterfront",
    "751" => "line-SLWashington",
    "749" => "line-SLWashington"
  }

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
