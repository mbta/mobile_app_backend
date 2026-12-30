defmodule MobileAppBackend.Alerts.AlertSummary.DirectionTest do
  use ExUnit.Case, async: true
  import MobileAppBackend.Factory
  import Mox

  alias MobileAppBackend.Alerts.AlertSummary.Direction
  alias MobileAppBackend.GlobalDataCache

  setup :verify_on_exit!

  describe "new/2" do
    test "basic case gets correct values" do
      route =
        build(:route,
          direction_names: ["Wrong Name", "Right Name"],
          direction_destinations: ["Wrong Destination", "Right Destination"]
        )

      direction = Direction.new(1, route)
      assert %Direction{name: "Right Name", destination: "Right Destination", id: 1} = direction
    end

    test "special cases get correct values" do
      green_b =
        build(:route,
          id: "Green-B",
          direction_names: ["West", "East"],
          direction_destinations: ["Boston College", "Government Center"]
        )

      red =
        build(:route,
          id: "Red",
          direction_names: ["South", "North"],
          direction_destinations: ["Ashmont/Braintree", "Alewife"]
        )

      assert %Direction{name: "West", destination: "Copley & West"} =
               Direction.new(0, green_b, "place-armnl", [
                 "place-gover",
                 "place-pktrm",
                 "place-armnl",
                 "place-hymnl",
                 "place-kencl",
                 "place-lake"
               ])

      assert %Direction{name: "East", destination: "Gov Ctr & North"} =
               Direction.new(1, green_b, "place-armnl", [
                 "place-lake",
                 "place-kencl",
                 "place-hymnl",
                 "place-armnl",
                 "place-pktrm",
                 "place-gover"
               ])

      assert %Direction{name: "South", destination: "Ashmont"} =
               Direction.new(0, red, "place-shmnl", [
                 "place-alfcl",
                 "place-jfk",
                 "place-shmnl",
                 "place-asmnl"
               ])

      assert %Direction{name: "North", destination: "Alewife"} =
               Direction.new(1, red, "place-shmnl", [
                 "place-asmnl",
                 "place-shmnl",
                 "place-jfk",
                 "place-alfcl"
               ])
    end
  end

  describe "get_directions/4" do
    test "both direction helper provides correct values" do
      Mox.stub_with(MobileAppBackend.HTTPMock, Test.Support.HTTPStub)
      global = GlobalDataCache.get_data()
      stop = global.stops["place-bckhl"]
      route = global.routes["Green-E"]

      trip1 =
        build(:trip,
          route_pattern_id: "rp1",
          stop_ids: ["place-mdftf", "place-armnl", "place-bckhl", "place-hsmnl"]
        )

      route_pattern1 =
        build(:route_pattern,
          route_id: route.id,
          id: "rp1",
          representative_trip_id: trip1.id,
          direction_id: 0,
          typicality: :atypical
        )

      route_pattern2 = global.route_patterns["Green-E-886-0"]
      route_pattern3 = global.route_patterns["Green-E-886-1"]

      global =
        global
        |> put_in([:trips, trip1.id], trip1)
        |> put_in([:route_patterns, route_pattern1.id], route_pattern1)

      patterns = [route_pattern1, route_pattern2, route_pattern3]
      directions = Direction.get_directions(global, stop, route, patterns)

      assert [%Direction{destination: "Heath Street"}, %Direction{destination: "Park St & North"}] =
               directions
    end
  end

  describe "get_directions_for_line/3" do
    test "at different stops along the GL" do
      Mox.stub_with(MobileAppBackend.HTTPMock, Test.Support.HTTPStub)
      global = GlobalDataCache.get_data()
      south_st = global.stops["place-sougr"]
      kenmore = global.stops["place-kencl"]
      hynes = global.stops["place-hymnl"]
      gov = global.stops["place-gover"]
      magoun = global.stops["place-mgngl"]
      route_pattern_b1 = global.route_patterns["Green-B-812-0"]
      route_pattern_b2 = global.route_patterns["Green-B-812-1"]
      route_pattern_c1 = global.route_patterns["Green-C-832-0"]
      route_pattern_c2 = global.route_patterns["Green-C-832-1"]
      route_pattern_e1 = global.route_patterns["Green-E-886-0"]
      route_pattern_e2 = global.route_patterns["Green-E-886-1"]

      assert [
               %Direction{destination: "Boston College"},
               %Direction{destination: "Park St & North"}
             ] =
               Direction.get_directions_for_line(global, south_st, [
                 route_pattern_b1,
                 route_pattern_b2
               ])

      assert [%Direction{destination: nil}, %Direction{destination: "Park St & North"}] =
               Direction.get_directions_for_line(global, kenmore, [
                 route_pattern_b1,
                 route_pattern_b2,
                 route_pattern_c1,
                 route_pattern_c2
               ])

      assert [
               %Direction{destination: "Kenmore & West"},
               %Direction{destination: "Park St & North"}
             ] =
               Direction.get_directions_for_line(global, hynes, [
                 route_pattern_b1,
                 route_pattern_b2,
                 route_pattern_c1,
                 route_pattern_c2
               ])

      assert [
               %Direction{destination: "Copley & West"},
               %Direction{destination: "North Station & North"}
             ] =
               Direction.get_directions_for_line(global, gov, [
                 route_pattern_b1,
                 route_pattern_b2,
                 route_pattern_c1,
                 route_pattern_c2,
                 route_pattern_e1,
                 route_pattern_e2
               ])

      assert [%Direction{destination: "Copley & West"}, %Direction{destination: "Medford/Tufts"}] =
               Direction.get_directions_for_line(global, magoun, [
                 route_pattern_e1,
                 route_pattern_e2
               ])
    end

    test "at different stops along SLWaterfront" do
      direction_id = 0
      route_id = "741"

      # Test at South Station - should have special case label
      result_sstat =
        Direction.get_special_case_destination(
          direction_id,
          route_id,
          "place-sstat",
          ["place-sstat", "place-conrd", "17091"]
        )

      assert result_sstat == "Airport/Design Center/Chelsea"

      # Test at first stop on SL1 branch returns nil
      result_17091 =
        Direction.get_special_case_destination(
          direction_id,
          route_id,
          "17091",
          ["place-sstat", "place-conrd", "17091"]
        )

      assert is_nil(result_17091)

      # Test SLWaterfront direction 1 has no special cases
      result_direction_1 =
        Direction.get_special_case_destination(
          1,
          route_id,
          "place-sstat",
          ["17091", "place-conrd", "place-sstat"]
        )

      assert is_nil(result_direction_1)
    end

    test "at different stops along SLWashington" do
      direction_id = 1
      route_id = "751"

      # Test at Nubian Station - should have special case label
      result_nubn =
        Direction.get_special_case_destination(
          direction_id,
          route_id,
          "place-nubn",
          ["place-nubn", "6565", "6537", "6567"]
        )

      assert result_nubn == "South Station/Downtown Crossing"

      # Test at first stop after branching returns nil
      result_6537 =
        Direction.get_special_case_destination(
          direction_id,
          route_id,
          "6537",
          ["place-nubn", "6537"]
        )

      assert is_nil(result_6537)
    end
  end
end
