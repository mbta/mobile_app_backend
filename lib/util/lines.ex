defmodule Util.Lines do
  @moduledoc """
  Utility functions for special casing behavior for specific transit lines
  """
@line_routes %{
  "line-Green" => ~w(Green-B Green-C Green-D Green-E),
  "line-SLWaterfront" => ~w(741 742 743 746),
  "line-SLWashington" => ~w(749 751)
}

@route_to_line for {line, routes} <- @line_routes, route <- routes, into: %{}, do: {route, line}

@sl_waterfront_routes MapSet.new(@line_routes["line-SLWaterfront"])
@sl_washington_routes MapSet.new(@line_routes["line-SLWashington"])
@gl_routes MapSet.new(@line_routes["line-Green"])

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
