defmodule MobileAppBackendWeb.TripControllerTest do
  use HttpStub.Case
  use MobileAppBackendWeb.ConnCase
  import Mox
  import Test.Support.Helpers
  import MobileAppBackend.Factory

  describe "GET /api/trip unit tests" do
    setup do
      verify_on_exit!()
      reassign_env(:mobile_app_backend, MBTAV3API.Repository, RepositoryMock)
    end

    test "when trip found, return trip data",
         %{conn: conn} do
      trip =
        build(:trip,
          id: "trip_id",
          stop_ids: ["Harvard", "Nubian"],
          route_id: "66",
          route_pattern_id: "66-6-1",
          direction_id: "1",
          shape_id: "66_shape",
          headsign: "Nubian via Allston"
        )

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "trip" => %{
                 "id" => "trip_id",
                 "stop_ids" => ["Harvard", "Nubian"],
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-6-1",
                 "shape_id" => "66_shape",
                 "headsign" => "Nubian via Allston"
               }
             } =
               response
    end

    test "when trip found without related stops, falls back to route pattern stops",
         %{conn: conn} do
      route_pattern =
        build(:route_pattern, %{id: "66-6-1", representative_trip_id: "rep_trip"})

      trip =
        build(:trip,
          id: "trip_id",
          stop_ids: [],
          route_id: "66",
          route_pattern_id: "66-6-1",
          direction_id: "1",
          shape_id: "66_shape",
          headsign: "Nubian via Allston"
        )

      rep_trip = build(:trip, %{id: "rep_trip", stop_ids: ["Harvard", "Nubian"]})

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [route_pattern, rep_trip])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "trip" => %{
                 "id" => "trip_id",
                 "stop_ids" => ["Harvard", "Nubian"],
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-6-1",
                 "shape_id" => "66_shape",
                 "headsign" => "Nubian via Allston"
               }
             } =
               response
    end

    test "when trip found without related stops but route pattern doesn't resolve, returns empty list",
         %{conn: conn} do
      trip =
        build(:trip,
          id: "trip_id",
          stop_ids: [],
          route_id: "66",
          route_pattern_id: "66-6-1",
          direction_id: "1",
          shape_id: "66_shape",
          headsign: "Nubian via Allston"
        )

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "trip" => %{
                 "id" => "trip_id",
                 "stop_ids" => [],
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-6-1",
                 "shape_id" => "66_shape",
                 "headsign" => "Nubian via Allston"
               }
             } =
               response
    end

    @tag capture_log: true
    test "when trip not found, 404 error",
         %{conn: conn} do
      RepositoryMock
      |> expect(:trips, 1, fn _params, _opts ->
        ok_response([])
      end)

      conn =
        get(conn, "/api/trip", %{"trip_id" => "unknown_trip_id"})

      response = json_response(conn, 404)

      assert %{"message" => "Trip not found: unknown_trip_id"} = response
    end
  end

  describe "GET /api/trip/map-friendly unit tests" do
    setup do
      verify_on_exit!()
      reassign_env(:mobile_app_backend, MBTAV3API.Repository, RepositoryMock)
    end

    test "when trip found with related stops, returns shape and stop data",
         %{conn: conn} do
      route = build(:route, id: "66", type: :bus)
      stop1 = build(:stop, id: "Harvard", parent_station_id: "Harvard", location_type: :stop)
      stop2 = build(:stop, id: "Nubian", parent_station_id: "Nubian", location_type: :stop)
      route_pattern = build(:route_pattern, %{id: "66-0-1", route_id: route.id})
      shape = build(:shape, id: "66_shape", polyline: "66_shape_polyline")

      trip =
        build(:trip,
          id: "trip_id",
          route_id: route.id,
          route_pattern_id: route_pattern.id,
          direction_id: "1",
          shape_id: shape.id,
          stop_ids: [stop1.id, stop2.id]
        )

      pattern_trip =
        build(:trip, %{
          id: route_pattern.representative_trip_id,
          shape_id: shape.id,
          stop_ids: [stop1.id, stop2.id]
        })

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape, route, route_pattern, pattern_trip, stop1, stop2])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map-friendly", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "map_friendly_route_shapes" => [
                 %{
                   "route_id" => "66",
                   "route_shapes" => [
                     %{
                       "direction_id" => 0,
                       "route_segments" => [
                         %{
                           "id" => "Harvard-Nubian",
                           "other_patterns_by_stop_id" => %{},
                           "source_route_id" => "66",
                           "source_route_pattern_id" => "66-0-1",
                           "stop_ids" => ["Harvard", "Nubian"]
                         }
                       ],
                       "shape" => %{"id" => "66_shape", "polyline" => "66_shape_polyline"},
                       "source_route_id" => "66",
                       "source_route_pattern_id" => "66-0-1"
                     }
                   ]
                 }
               ]
             } =
               response
    end

    test "when trip found without related stops, falls back to route pattern stops",
         %{conn: conn} do
      route = build(:route, id: "66", type: :bus)
      stop1 = build(:stop, id: "Harvard", parent_station_id: "Harvard", location_type: :stop)
      stop2 = build(:stop, id: "Nubian", parent_station_id: "Nubian", location_type: :stop)
      route_pattern = build(:route_pattern, %{id: "66-0-1", route_id: route.id})
      shape = build(:shape, id: "66_shape", polyline: "66_shape_polyline")

      trip =
        build(:trip,
          id: "trip_id",
          route_id: route.id,
          route_pattern_id: route_pattern.id,
          direction_id: "1",
          shape_id: shape.id,
          stop_ids: []
        )

      pattern_trip =
        build(:trip, %{
          id: route_pattern.representative_trip_id,
          shape_id: shape.id,
          stop_ids: [stop1.id, stop2.id]
        })

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape, route, route_pattern, pattern_trip, stop1, stop2])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map-friendly", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "map_friendly_route_shapes" => [
                 %{
                   "route_id" => "66",
                   "route_shapes" => [
                     %{
                       "direction_id" => 0,
                       "route_segments" => [
                         %{
                           "id" => "Harvard-Nubian",
                           "other_patterns_by_stop_id" => %{},
                           "source_route_id" => "66",
                           "source_route_pattern_id" => "66-0-1",
                           "stop_ids" => ["Harvard", "Nubian"]
                         }
                       ],
                       "shape" => %{"id" => "66_shape", "polyline" => "66_shape_polyline"},
                       "source_route_id" => "66",
                       "source_route_pattern_id" => "66-0-1"
                     }
                   ]
                 }
               ]
             } =
               response
    end

    test "when multiple trip ids given, returns shapes for all of them",
         %{conn: conn} do
      route1 = build(:route, id: "66", type: :bus, sort_order: 1)
      route2 = build(:route, id: "1", type: :bus, sort_order: 0)
      stop1 = build(:stop, id: "Harvard", parent_station_id: "Harvard", location_type: :stop)
      stop2 = build(:stop, id: "Nubian", parent_station_id: "Nubian", location_type: :stop)
      stop3 = build(:stop, id: "Central", parent_station_id: "Central", location_type: :stop)

      route_pattern1 =
        build(:route_pattern, %{id: "66-0-1", route_id: route1.id, representative_trip_id: "rep1"})

      route_pattern2 =
        build(:route_pattern, %{id: "1-0-1", route_id: route2.id, representative_trip_id: "rep2"})

      shape1 = build(:shape, id: "66_shape", polyline: "66_shape_polyline")
      shape2 = build(:shape, id: "1_shape", polyline: "1_shape_polyline")

      trip1 =
        build(:trip,
          id: "trip1",
          route_id: route1.id,
          route_pattern_id: route_pattern1.id,
          shape_id: shape1.id,
          stop_ids: [stop1.id, stop2.id]
        )

      trip2 =
        build(:trip,
          id: "trip2",
          route_id: route2.id,
          route_pattern_id: route_pattern2.id,
          shape_id: shape2.id,
          stop_ids: [stop1.id, stop3.id]
        )

      rep1 = build(:trip, %{id: "rep1", shape_id: shape1.id, stop_ids: [stop1.id, stop2.id]})
      rep2 = build(:trip, %{id: "rep2", shape_id: shape2.id, stop_ids: [stop1.id, stop3.id]})

      RepositoryMock
      |> expect(:trips, 2, fn params, _opts ->
        case params |> Keyword.get(:filter) |> Keyword.get(:id) do
          "trip1" ->
            ok_response([trip1], [shape1, route1, route_pattern1, rep1, stop1, stop2])

          "trip2" ->
            ok_response([trip2], [shape2, route2, route_pattern2, rep2, stop1, stop3])

          _ ->
            ok_response([])
        end
      end)

      conn = get(conn, "/api/trip/map-friendly", %{"trip_id" => "trip1, trip2"})

      assert %{
               "map_friendly_route_shapes" => [
                 %{
                   "route_id" => "1",
                   "route_shapes" => [
                     %{
                       "shape" => %{"id" => "1_shape"},
                       "source_route_pattern_id" => "1-0-1"
                     }
                   ]
                 },
                 %{
                   "route_id" => "66",
                   "route_shapes" => [
                     %{
                       "shape" => %{"id" => "66_shape"},
                       "source_route_pattern_id" => "66-0-1"
                     }
                   ]
                 }
               ]
             } = json_response(conn, 200)
    end

    test "when one of multiple trip ids is not found, returns 404 error",
         %{conn: conn} do
      route = build(:route, id: "66", type: :bus)
      route_pattern = build(:route_pattern, %{id: "66-0-1", route_id: route.id})
      trip = build(:trip, id: "trip_id", route_id: route.id, route_pattern_id: route_pattern.id)

      RepositoryMock
      |> expect(:trips, 2, fn params, _opts ->
        case params |> Keyword.get(:filter) |> Keyword.get(:id) do
          "trip_id" -> ok_response([trip], [route, route_pattern])
          _ -> ok_response([])
        end
      end)

      conn = get(conn, "/api/trip/map-friendly", %{"trip_id" => "trip_id,unknown_trip_id"})

      assert %{"message" => "Trip not found: unknown_trip_id"} = json_response(conn, 404)
    end

    test "when trip found without route pattern, returns 404 error",
         %{conn: conn} do
      trip =
        build(:trip,
          id: "trip_id",
          route_id: "66",
          route_pattern_id: nil,
          direction_id: "1",
          shape_id: "66_shape",
          stop_ids: []
        )

      shape = build(:shape, id: trip.shape_id, polyline: "66_shape_polyline")

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map-friendly", %{"trip_id" => trip.id})

      response = json_response(conn, 404)

      assert %{"message" => "Missing route pattern for trip trip_id"} = response
    end

    @tag capture_log: true
    test "when trip not found, 404 error",
         %{conn: conn} do
      RepositoryMock
      |> expect(:trips, 1, fn _params, _opts ->
        ok_response([])
      end)

      conn =
        get(conn, "/api/trip/map-friendly", %{"trip_id" => "unknown_trip_id"})

      response = json_response(conn, 404)

      assert %{"message" => "Trip not found: unknown_trip_id"} = response
    end
  end

  describe "GET /api/trip/map unit tests" do
    setup do
      verify_on_exit!()
      reassign_env(:mobile_app_backend, MBTAV3API.Repository, RepositoryMock)
    end

    test "when trip found with related stops, returns shape and stop data",
         %{conn: conn} do
      trip =
        build(:trip,
          id: "trip_id",
          route_id: "66",
          route_pattern_id: "66-0-1",
          direction_id: "1",
          shape_id: "66_shape",
          stop_ids: ["Harvard", "Nubian"]
        )

      route_pattern = build(:route_pattern, %{id: "66-0-1"})

      shape = build(:shape, id: trip.shape_id, polyline: "66_shape_polyline")

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape, route_pattern])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "shape_with_stops" => %{
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-0-1",
                 "shape" => %{"id" => "66_shape", "polyline" => "66_shape_polyline"},
                 "stop_ids" => ["Harvard", "Nubian"]
               }
             } =
               response
    end

    test "when trip found without related stops, falls back to route pattern stops",
         %{conn: conn} do
      route_pattern =
        build(:route_pattern, %{id: "66-0-1", representative_trip_id: "rep_trip"})

      trip =
        build(:trip,
          id: "trip_id",
          route_id: "66",
          route_pattern_id: "66-0-1",
          direction_id: "1",
          shape_id: "66_shape",
          stop_ids: []
        )

      rep_trip = build(:trip, %{id: "rep_trip", stop_ids: ["Harvard", "Nubian"]})

      shape = build(:shape, id: trip.shape_id, polyline: "66_shape_polyline")

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape, route_pattern, rep_trip])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "shape_with_stops" => %{
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-0-1",
                 "shape" => %{"id" => "66_shape", "polyline" => "66_shape_polyline"},
                 "stop_ids" => ["Harvard", "Nubian"]
               }
             } =
               response
    end

    test "when trip found without related stops but route pattern doesn't resolve, returns empty list",
         %{conn: conn} do
      trip =
        build(:trip,
          id: "trip_id",
          route_id: "66",
          route_pattern_id: "66-0-1",
          direction_id: "1",
          shape_id: "66_shape",
          stop_ids: []
        )

      shape = build(:shape, id: trip.shape_id, polyline: "66_shape_polyline")

      RepositoryMock
      |> expect(:trips, 1, fn params, _opts ->
        case params
             |> Keyword.get(:filter)
             |> Keyword.get(:id) do
          "trip_id" ->
            ok_response([trip], [shape])

          _ ->
            ok_response([])
        end
      end)

      conn =
        get(conn, "/api/trip/map", %{"trip_id" => trip.id})

      response = json_response(conn, 200)

      assert %{
               "shape_with_stops" => %{
                 "direction_id" => "1",
                 "route_id" => "66",
                 "route_pattern_id" => "66-0-1",
                 "shape" => %{"id" => "66_shape", "polyline" => "66_shape_polyline"},
                 "stop_ids" => []
               }
             } =
               response
    end

    @tag capture_log: true
    test "when trip not found, 404 error",
         %{conn: conn} do
      RepositoryMock
      |> expect(:trips, 1, fn _params, _opts ->
        ok_response([])
      end)

      conn =
        get(conn, "/api/trip/map", %{"trip_id" => "unknown_trip_id"})

      response = json_response(conn, 404)

      assert %{"message" => "Trip not found: unknown_trip_id"} = response
    end
  end
end
