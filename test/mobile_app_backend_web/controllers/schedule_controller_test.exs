defmodule MobileAppBackendWeb.ScheduleControllerTest do
  require Logger
  use MobileAppBackendWeb.ConnCase
  use HttpStub.Case
  import ExUnit.CaptureLog
  import Mox
  import MobileAppBackend.Factory
  import Test.Support.Helpers
  import Test.Support.Sigils

  describe "stop schedules" do
    setup do
      verify_on_exit!()
      reassign_env(:mobile_app_backend, MBTAV3API.Repository, RepositoryMock)
    end

    test "returns schedules", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: ~B[2024-03-13 01:07:00],
          departure_time: ~B[2024-03-13 01:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          route_id: "Green-B",
          stop_id: "70159",
          trip_id: "60565179"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-60565145-70158-590",
        arrival_time: "2024-03-13T01:15:00-04:00",
        departure_time: "2024-03-13T01:15:00-04:00",
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 590,
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565145"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{"Green-C" => %{type: :light_Rail}, "Green-B" => %{type: :light_rail}},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-boyls",
                   date: ~D[2024-03-12]
                 ],
                 include: :trip
               ] = params

        ok_response([s1, s2], [t1, t2])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "place-boyls",
          date_time: "2024-03-13T01:06:30-04:00"
        })

      assert %{
               "schedules" => [
                 %{
                   "arrival_time" => "2024-03-13T01:07:00-04:00",
                   "departure_time" => "2024-03-13T01:07:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565179-70159-90",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-B",
                   "stop_id" => "70159",
                   "stop_sequence" => 90,
                   "trip_id" => "60565179"
                 },
                 %{
                   "arrival_time" => "2024-03-13T01:15:00-04:00",
                   "departure_time" => "2024-03-13T01:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565145-70158-590",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-C",
                   "stop_id" => "70158",
                   "stop_sequence" => 590,
                   "trip_id" => "60565145"
                 }
               ],
               "trips" => %{
                 "60565145" => %{},
                 "60565179" => %{}
               }
             } = json_response(conn, 200)
    end

    test "returns schedules for multiple stops", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: ~B[2024-03-13 01:07:00],
          departure_time: ~B[2024-03-13 01:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          route_id: "Green-B",
          stop_id: "70159",
          trip_id: "60565179"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-60565145-70158-590",
        arrival_time: "2024-03-13T01:15:00-04:00",
        departure_time: "2024-03-13T01:15:00-04:00",
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 590,
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565145"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 3, fn -> :default_key end)
      |> expect(:get_data, 3, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{"Green-C" => %{type: :light_Rail}, "Green-B" => %{type: :light_rail}},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn [
                                 filter: [
                                   stop: "place-boyls",
                                   date: ~D[2024-03-12]
                                 ],
                                 include: :trip
                               ],
                               _opts ->
        ok_response([s1], [t1])
      end)
      |> expect(:schedules, fn [
                                 filter: [
                                   stop: "place-pktrm",
                                   date: ~D[2024-03-12]
                                 ],
                                 include: :trip
                               ],
                               _opts ->
        ok_response([s2], [t2])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "place-boyls,place-pktrm",
          date_time: "2024-03-13T01:06:30-04:00"
        })

      response = json_response(conn, 200)
      sorted_schedules = Enum.sort_by(response["schedules"], & &1["id"])

      assert [
               %{
                 "arrival_time" => "2024-03-13T01:15:00-04:00",
                 "departure_time" => "2024-03-13T01:15:00-04:00",
                 "drop_off_type" => "regular",
                 "id" => "schedule-60565145-70158-590",
                 "pick_up_type" => "regular",
                 "route_id" => "Green-C",
                 "stop_id" => "70158",
                 "stop_sequence" => 590,
                 "trip_id" => "60565145"
               },
               %{
                 "arrival_time" => "2024-03-13T01:07:00-04:00",
                 "departure_time" => "2024-03-13T01:07:00-04:00",
                 "drop_off_type" => "regular",
                 "id" => "schedule-60565179-70159-90",
                 "pick_up_type" => "regular",
                 "route_id" => "Green-B",
                 "stop_id" => "70159",
                 "stop_sequence" => 90,
                 "trip_id" => "60565179"
               }
             ] = sorted_schedules

      assert %{
               "trips" => %{
                 "60565145" => %{},
                 "60565179" => %{}
               }
             } = response
    end

    test "when given multiple child stops only fetches once for parent", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: ~B[2024-03-13 01:07:00],
          departure_time: ~B[2024-03-13 01:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          route_id: "Green-B",
          stop_id: "70159",
          trip_id: "60565179"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-60565145-70158-590",
        arrival_time: "2024-03-13T01:15:00-04:00",
        departure_time: "2024-03-13T01:15:00-04:00",
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 590,
        route_id: "Green-B",
        stop_id: "70158",
        trip_id: "60565145"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)

      boyls = build(:stop, id: "place-boyls")
      stop1 = build(:stop, id: s1.stop_id, parent_station_id: boyls.id)
      stop2 = build(:stop, id: s2.stop_id, parent_station_id: boyls.id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{"Green-B" => %{type: :light_rail}},
          route_patterns: %{},
          stops: %{stop1.id => stop1, stop2.id => stop2, boyls.id => boyls},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn [
                                 filter: [
                                   stop: "place-boyls",
                                   date: ~D[2024-03-12]
                                 ],
                                 include: :trip
                               ],
                               _opts ->
        ok_response([s1, s2], [t1, t2])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "#{stop1.id},#{stop2.id}",
          date_time: "2024-03-13T01:06:30-04:00"
        })

      response = json_response(conn, 200)
      sorted_schedules = Enum.sort_by(response["schedules"], & &1["id"])

      assert [
               %{
                 "arrival_time" => "2024-03-13T01:15:00-04:00",
                 "departure_time" => "2024-03-13T01:15:00-04:00",
                 "drop_off_type" => "regular",
                 "id" => "schedule-60565145-70158-590",
                 "pick_up_type" => "regular",
                 "route_id" => "Green-B",
                 "stop_id" => "70158",
                 "stop_sequence" => 590,
                 "trip_id" => "60565145"
               },
               %{
                 "arrival_time" => "2024-03-13T01:07:00-04:00",
                 "departure_time" => "2024-03-13T01:07:00-04:00",
                 "drop_off_type" => "regular",
                 "id" => "schedule-60565179-70159-90",
                 "pick_up_type" => "regular",
                 "route_id" => "Green-B",
                 "stop_id" => "70159",
                 "stop_sequence" => 90,
                 "trip_id" => "60565179"
               }
             ] = sorted_schedules

      assert %{
               "trips" => %{
                 "60565145" => %{},
                 "60565179" => %{}
               }
             } = response
    end

    @tag :capture_log
    test "when any stop fetch errors, then returns error", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: ~B[2024-03-13 01:07:00],
          departure_time: ~B[2024-03-13 01:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          route_id: "Green-B",
          stop_id: "70159",
          trip_id: "60565179"
        }

      t1 = build(:trip, id: s1.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 1, fn -> :default_key end)
      |> expect(:get_data, 1, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-boyls",
                   date: ~D[2024-03-12]
                 ],
                 include: :trip
               ] = params

        ok_response([s1], [t1])
      end)
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-pktrm",
                   date: ~D[2024-03-12]
                 ],
                 include: :trip
               ] = params

        {:error, :some_error_message}
      end)

      {conn, log} =
        with_log([level: :warning], fn ->
          get(conn, "/api/schedules", %{
            stop_ids: "place-boyls,place-pktrm",
            date_time: "2024-03-13T01:06:30-04:00"
          })
        end)

      assert %{"error" => "fetch_failed"} = json_response(conn, 500)

      assert log =~ "skipped returning schedules due to error"
    end

    @tag :capture_log
    test "when stop fetch times out, then cleanly returns error", %{conn: conn} do
      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 1, fn -> :default_key end)
      |> expect(:get_data, 1, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, 2, fn _params, _opts ->
        Process.sleep(200)
      end)

      {conn, log} =
        with_log([level: :warning], fn ->
          get(conn, "/api/schedules", %{
            stop_ids: "place-boyls,place-pktrm",
            date_time: "2024-03-13T01:06:30-04:00",
            timeout: 100
          })
        end)

      assert %{"error" => "fetch_failed"} = json_response(conn, 500)

      assert log =~ "fetch_schedules_parallel"
      assert log =~ "timeout"
    end

    test "gracefully handles empty stops", %{conn: conn} do
      conn = get(conn, "/api/schedules", %{stop_ids: "", date_time: "2024-10-28T15:29:06-04:00"})
      assert json_response(conn, 200) == %{"schedules" => [], "trips" => %{}}
    end

    test "does not filter ferry or cr schedules in the past", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-1-cr-stop-0",
          arrival_time: ~B[2024-03-13 08:07:00],
          departure_time: ~B[2024-03-13 08:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 0,
          route_id: "CR-NewBedford",
          stop_id: "cr-stop",
          trip_id: "1"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-2-cr-stop-0",
        arrival_time: ~B[2024-03-13 08:15:00],
        departure_time: ~B[2024-03-13 08:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "CR-NewBedford",
        stop_id: "cr-stop",
        trip_id: "2"
      }

      s3 = %MBTAV3API.Schedule{
        id: "schedule-3-ferry-stop-0",
        arrival_time: ~B[2024-03-13 08:15:00],
        departure_time: ~B[2024-03-13 08:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "Boat-F4",
        stop_id: "ferry-stop",
        trip_id: "3"
      }

      s4 = %MBTAV3API.Schedule{
        id: "schedule-4-ferry-stop-0",
        arrival_time: ~B[2024-03-13 08:30:00],
        departure_time: ~B[2024-03-13 08:30:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "Boat-F4",
        stop_id: "ferry-stop",
        trip_id: "4"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)
      t3 = build(:trip, id: s3.trip_id)
      t4 = build(:trip, id: s4.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 3, fn -> :default_key end)
      |> expect(:get_data, 3, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{"CR-NewBedford" => %{type: :commuter_rail}, "Boat-F4" => %{type: :ferry}},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, 2, fn params, _opts ->
        case params do
          [
            filter: [
              stop: "cr-stop",
              date: ~D[2024-03-13]
            ],
            include: :trip
          ] ->
            ok_response([s1, s2], [t1, t2])

          [
            filter: [
              stop: "ferry-stop",
              date: ~D[2024-03-13]
            ],
            include: :trip
          ] ->
            ok_response([s3, s4], [t3, t4])

          _ ->
            flunk("unexpected params: #{inspect(params)}")
        end
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "cr-stop,ferry-stop",
          date_time: "2024-03-13T11:00:30-04:00"
        })

      response = json_response(conn, 200)
      sorted_schedules = Enum.sort_by(response["schedules"], & &1["id"])

      assert [
               %{
                 "id" => "schedule-1-cr-stop-0",
                 "arrival_time" => "2024-03-13T08:07:00-04:00",
                 "departure_time" => "2024-03-13T08:07:00-04:00",
                 "drop_off_type" => "regular",
                 "pick_up_type" => "regular",
                 "stop_sequence" => 0,
                 "route_id" => "CR-NewBedford",
                 "stop_id" => "cr-stop",
                 "trip_id" => "1"
               },
               %{
                 "id" => "schedule-2-cr-stop-0",
                 "arrival_time" => "2024-03-13T08:15:00-04:00",
                 "departure_time" => "2024-03-13T08:15:00-04:00",
                 "drop_off_type" => "regular",
                 "pick_up_type" => "regular",
                 "stop_sequence" => 0,
                 "route_id" => "CR-NewBedford",
                 "stop_id" => "cr-stop",
                 "trip_id" => "2"
               },
               %{
                 "id" => "schedule-3-ferry-stop-0",
                 "arrival_time" => "2024-03-13T08:15:00-04:00",
                 "departure_time" => "2024-03-13T08:15:00-04:00",
                 "drop_off_type" => "regular",
                 "pick_up_type" => "regular",
                 "stop_sequence" => 0,
                 "route_id" => "Boat-F4",
                 "stop_id" => "ferry-stop",
                 "trip_id" => "3"
               },
               %{
                 "id" => "schedule-4-ferry-stop-0",
                 "arrival_time" => "2024-03-13T08:30:00-04:00",
                 "departure_time" => "2024-03-13T08:30:00-04:00",
                 "drop_off_type" => "regular",
                 "pick_up_type" => "regular",
                 "stop_sequence" => 0,
                 "route_id" => "Boat-F4",
                 "stop_id" => "ferry-stop",
                 "trip_id" => "4"
               }
             ] = sorted_schedules

      assert %{
               "trips" => %{
                 "1" => %{},
                 "2" => %{},
                 "3" => %{},
                 "4" => %{}
               }
             } = response
    end

    test "does not filter the final trip for every unique route and direction combination", %{
      conn: conn
    } do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-1-1259-0",
          arrival_time: ~B[2024-03-14 00:07:00],
          departure_time: ~B[2024-03-14 00:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 0,
          route_id: "66",
          stop_id: "1259",
          trip_id: "1"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-2-1259-0",
        arrival_time: ~B[2024-03-14 00:15:00],
        departure_time: ~B[2024-03-14 00:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "66",
        stop_id: "1259",
        trip_id: "2"
      }

      s3 = %MBTAV3API.Schedule{
        id: "schedule-3-1259-0",
        arrival_time: ~B[2024-03-14 00:15:00],
        departure_time: ~B[2024-03-14 00:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "66",
        stop_id: "1259",
        trip_id: "3"
      }

      s4 = %MBTAV3API.Schedule{
        id: "schedule-4-1259-0",
        arrival_time: ~B[2024-03-14 00:30:00],
        departure_time: ~B[2024-03-14 00:30:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "66",
        stop_id: "1259",
        trip_id: "4"
      }

      s5 = %MBTAV3API.Schedule{
        id: "schedule-5-1259-0",
        arrival_time: ~B[2024-03-14 00:15:00],
        departure_time: ~B[2024-03-14 00:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "44",
        stop_id: "1259",
        trip_id: "5"
      }

      s6 = %MBTAV3API.Schedule{
        id: "schedule-6-1259-0",
        arrival_time: ~B[2024-03-14 00:30:00],
        departure_time: ~B[2024-03-14 00:30:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 0,
        route_id: "44",
        stop_id: "1259",
        trip_id: "6"
      }

      t1 = build(:trip, id: s1.trip_id, direction_id: 0)
      t2 = build(:trip, id: s2.trip_id, direction_id: 0)
      t3 = build(:trip, id: s3.trip_id, direction_id: 1)
      t4 = build(:trip, id: s4.trip_id, direction_id: 1)
      t5 = build(:trip, id: s5.trip_id, direction_id: 0)
      t6 = build(:trip, id: s6.trip_id, direction_id: 0)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{
            "44" => build(:route, id: "44", type: :bus),
            "66" => build(:route, id: "66", type: :bus)
          },
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "1259",
                   date: ~D[2024-03-13]
                 ],
                 include: :trip
               ] = params

        ok_response([s1, s2, s3, s4, s5, s6], [t1, t2, t3, t4, t5, t6])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "1259",
          date_time: "2024-03-14T02:31:30-04:00"
        })

      assert %{
               "schedules" => [
                 %{
                   "id" => "schedule-2-1259-0",
                   "arrival_time" => "2024-03-14T00:15:00-04:00",
                   "departure_time" => "2024-03-14T00:15:00-04:00",
                   "drop_off_type" => "regular",
                   "pick_up_type" => "regular",
                   "stop_sequence" => 0,
                   "route_id" => "66",
                   "stop_id" => "1259",
                   "trip_id" => "2"
                 },
                 %{
                   "id" => "schedule-4-1259-0",
                   "arrival_time" => "2024-03-14T00:30:00-04:00",
                   "departure_time" => "2024-03-14T00:30:00-04:00",
                   "drop_off_type" => "regular",
                   "pick_up_type" => "regular",
                   "stop_sequence" => 0,
                   "route_id" => "66",
                   "stop_id" => "1259",
                   "trip_id" => "4"
                 },
                 %{
                   "id" => "schedule-6-1259-0",
                   "arrival_time" => "2024-03-14T00:30:00-04:00",
                   "departure_time" => "2024-03-14T00:30:00-04:00",
                   "drop_off_type" => "regular",
                   "pick_up_type" => "regular",
                   "stop_sequence" => 0,
                   "route_id" => "44",
                   "stop_id" => "1259",
                   "trip_id" => "6"
                 }
               ],
               "trips" => %{
                 "2" => %{},
                 "4" => %{},
                 "6" => %{}
               }
             } = json_response(conn, 200)
    end

    test "propagates log metadata when fetching in parallel", %{conn: conn} do
      request_id = "req1234"
      user_agent = "userAgent"

      conn =
        conn
        |> put_req_header("x-request-id", request_id)
        |> put_req_header("user-agent", user_agent)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> stub(:default_key, fn -> :default_key end)
      |> stub(:get_data, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, 2, fn params, _ ->
        filter_stop = params[:filter][:stop]
        Logger.warning("schedules stop=#{filter_stop} pid=#{inspect(self())}")
        ok_response([])
      end)

      {conn, log} =
        with_log(fn ->
          get(conn, "/api/schedules", %{
            stop_ids: "1,2",
            date_time: "2026-04-07T16:15:00-04:00"
          })
        end)

      request_id = get_resp_header(conn, "x-request-id")
      log_lines = String.split(log, "\n")

      stop1_line = Enum.find(log_lines, &(&1 =~ "stop=1"))
      stop2_line = Enum.find(log_lines, &(&1 =~ "stop=2"))

      assert stop1_line =~ "request_id=#{request_id}"
      assert stop1_line =~ "user_agent=#{user_agent}"
      assert stop2_line =~ "request_id=#{request_id}"
      assert stop2_line =~ "user_agent=#{user_agent}"

      # double check that parallel fetch was actually used
      stop1_pid = stop1_line |> String.split(" ") |> Enum.find(&(&1 =~ "pid="))
      stop2_pid = stop2_line |> String.split(" ") |> Enum.find(&(&1 =~ "pid="))
      assert stop1_pid != stop2_pid
    end

    test "expands added routes", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: ~B[2024-03-13 01:07:00],
          departure_time: ~B[2024-03-13 01:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          added_route_ids: ["Green-C"],
          route_id: "Green-B",
          stop_id: "70159",
          trip_id: "60565179"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-60565145-70158-590",
        arrival_time: "2024-03-13T01:15:00-04:00",
        departure_time: "2024-03-13T01:15:00-04:00",
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 590,
        added_route_ids: ["Green-B"],
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565145"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{"Green-C" => %{type: :light_rail}, "Green-B" => %{type: :light_rail}},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-boyls",
                   date: ~D[2024-03-12]
                 ],
                 include: :trip
               ] = params

        ok_response([s1, s2], [t1, t2])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "place-boyls",
          date_time: "2024-03-13T01:06:30-04:00"
        })

      assert %{
               "schedules" => [
                 %{
                   "arrival_time" => "2024-03-13T01:07:00-04:00",
                   "departure_time" => "2024-03-13T01:07:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565179-70159-90",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-B",
                   "stop_id" => "70159",
                   "stop_sequence" => 90,
                   "trip_id" => "60565179"
                 },
                 %{
                   "arrival_time" => "2024-03-13T01:07:00-04:00",
                   "departure_time" => "2024-03-13T01:07:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565179-70159-90+rGreen-C",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-C",
                   "stop_id" => "70159",
                   "stop_sequence" => 90,
                   "trip_id" => "60565179"
                 },
                 %{
                   "arrival_time" => "2024-03-13T01:15:00-04:00",
                   "departure_time" => "2024-03-13T01:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565145-70158-590",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-C",
                   "stop_id" => "70158",
                   "stop_sequence" => 590,
                   "trip_id" => "60565145"
                 },
                 %{
                   "arrival_time" => "2024-03-13T01:15:00-04:00",
                   "departure_time" => "2024-03-13T01:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565145-70158-590+rGreen-B",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-B",
                   "stop_id" => "70158",
                   "stop_sequence" => 590,
                   "trip_id" => "60565145"
                 }
               ],
               "trips" => %{
                 "60565145" => %{},
                 "60565179" => %{}
               }
             } = json_response(conn, 200)
    end
  end

  describe "trip schedules" do
    setup do
      verify_on_exit!()
      reassign_env(:mobile_app_backend, MBTAV3API.Repository, RepositoryMock)
      :ok
    end

    test "finds individual trip schedules if available", %{conn: conn} do
      trip = %MBTAV3API.Trip{
        id: "61723264",
        direction_id: 1,
        headsign: "Ashmont",
        route_pattern_id: "Mattapan-_-1",
        shape_id: "899_0008",
        stop_ids: nil
      }

      trip_id = trip.id

      s1 = %MBTAV3API.Schedule{
        id: "schedule-61723264-70276-1",
        arrival_time: nil,
        departure_time: ~B[2024-05-07 12:30:00],
        drop_off_type: :unavailable,
        pick_up_type: :regular,
        stop_sequence: 1,
        route_id: "Mattapan",
        stop_id: "70276",
        trip_id: trip_id
      }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-61723264-70274-2",
        arrival_time: ~B[2024-05-07 12:31:00],
        departure_time: ~B[2024-05-07 12:31:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 2,
        route_id: "Mattapan",
        stop_id: "70274",
        trip_id: trip_id
      }

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [trip: ^trip_id],
                 include: [trip: :from_trip_transfers],
                 sort: {:stop_sequence, :asc}
               ] = params

        ok_response([s1, s2], [trip])
      end)

      conn =
        get(conn, "/api/schedules", %{trip_id: trip_id})

      assert %{
               "type" => "schedules",
               "schedules" => [
                 %{
                   "arrival_time" => nil,
                   "departure_time" => "2024-05-07T12:30:00-04:00",
                   "drop_off_type" => "unavailable",
                   "id" => "schedule-61723264-70276-1",
                   "pick_up_type" => "regular",
                   "route_id" => "Mattapan",
                   "stop_id" => "70276",
                   "stop_sequence" => 1,
                   "trip_id" => "61723264"
                 },
                 %{
                   "arrival_time" => "2024-05-07T12:31:00-04:00",
                   "departure_time" => "2024-05-07T12:31:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-61723264-70274-2",
                   "pick_up_type" => "regular",
                   "route_id" => "Mattapan",
                   "stop_id" => "70274",
                   "stop_sequence" => 2,
                   "trip_id" => "61723264"
                 }
               ],
               "transfers" => []
             } = json_response(conn, 200)
    end

    test "falls back to route pattern stop_ids for added trips", %{conn: conn} do
      added_trip = %MBTAV3API.Trip{
        id: "ADDED-1591579641",
        direction_id: 0,
        headsign: "Mattapan",
        route_pattern_id: "Mattapan-_-0",
        shape_id: "canonical-899_0005",
        stop_ids: nil
      }

      added_trip_id = added_trip.id

      route_pattern = %MBTAV3API.RoutePattern{
        id: "Mattapan-_-0",
        canonical: true,
        direction_id: 0,
        name: "Ashmont - Mattapan",
        sort_order: 100_110_000,
        typicality: :typical,
        representative_trip_id: "canonical-Mattapan-C1-0",
        route_id: "Mattapan"
      }

      canonical_trip = %MBTAV3API.Trip{
        id: "canonical-Mattapan-C1-0",
        direction_id: 0,
        headsign: "Mattapan",
        route_pattern_id: "Mattapan-_-0",
        shape_id: "canonical-899_0005",
        stop_ids: ["70261", "70263", "70265", "70267", "70269", "70271", "70273", "70275"]
      }

      RepositoryMock
      |> expect(:schedules, fn [filter: [trip: ^added_trip_id], include: _, sort: _], _ ->
        ok_response([])
      end)
      |> expect(:trips, fn [filter: [id: ^added_trip_id], include: _, fields: _], _ ->
        ok_response([added_trip], [route_pattern, canonical_trip])
      end)

      conn = get(conn, "/api/schedules", %{trip_id: added_trip.id})

      assert %{
               "type" => "stop_ids",
               "stop_ids" => [
                 "70261",
                 "70263",
                 "70265",
                 "70267",
                 "70269",
                 "70271",
                 "70273",
                 "70275"
               ],
               "transfers" => []
             } = json_response(conn, 200)
    end

    defp transfer_chain_fixture(stop_lists, transfer_type \\ :in_seat) do
      trip_ids = Enum.map(1..length(stop_lists), &"trip-#{&1}")

      trips =
        trip_ids
        |> Enum.with_index()
        |> Map.new(fn {id, index} ->
          {id,
           %MBTAV3API.Trip{
             id: id,
             headsign: "Headsign #{index + 1}",
             route_pattern_id: "pattern",
             from_trip_transfer_ids:
               if(index + 1 < length(trip_ids), do: ["transfer-#{index + 1}"], else: [])
           }}
        end)

      transfers =
        trip_ids
        |> Enum.zip(Enum.drop(trip_ids, 1))
        |> Enum.with_index(1)
        |> Map.new(fn {{from, to}, index} ->
          {from,
           %MBTAV3API.Transfer{
             id: "transfer-#{index}",
             transfer_type: transfer_type,
             from_trip_id: from,
             to_trip_id: to,
             from_stop_id: "transfer-stop",
             to_stop_id: "transfer-stop"
           }}
        end)

      schedules =
        trip_ids
        |> Enum.zip(stop_lists)
        |> Map.new(fn {trip_id, stop_ids} ->
          {trip_id,
           stop_ids
           |> Enum.with_index(1)
           |> Enum.map(fn {stop_id, seq} ->
             build(:schedule,
               id: "#{trip_id}-#{stop_id}-#{seq}",
               trip_id: trip_id,
               stop_id: stop_id,
               stop_sequence: seq
             )
           end)}
        end)

      %{trips: trips, transfers: transfers, schedules: schedules}
    end

    defp stub_schedules_for_chain(
           %{trips: trips, transfers: transfers, schedules: schedules},
           opts \\ []
         ) do
      failing_trip_ids = Keyword.get(opts, :fail, [])

      RepositoryMock
      |> stub(:schedules, fn [
                               filter: [trip: trip_id],
                               include: [trip: :from_trip_transfers],
                               sort: {:stop_sequence, :asc}
                             ],
                             _ ->
        if trip_id in failing_trip_ids do
          {:error, :timeout}
        else
          ok_response(
            Map.get(schedules, trip_id, []),
            Enum.reject([trips[trip_id], transfers[trip_id]], &is_nil/1)
          )
        end
      end)
    end

    defp transfer_summary(transfers) do
      Enum.map(transfers, fn %{"trip" => %{"id" => id}, "schedules" => schedules} = c ->
        {id, c["transfer_stop_id"], Enum.map(schedules, & &1["stop_id"])}
      end)
    end

    test "includes in-seat transfers until the stop list loops", %{conn: conn} do
      fixture =
        transfer_chain_fixture([
          ["a", "b", "c"],
          ["c", "d", "e"],
          ["e", "f", "a"],
          ["a", "b", "c"],
          ["c", "d", "e"]
        ])

      stub_schedules_for_chain(fixture)

      conn = get(conn, "/api/schedules", %{trip_id: "trip-1"})

      assert %{"type" => "schedules", "transfers" => transfers} =
               json_response(conn, 200)

      assert [
               {"trip-2", "transfer-stop", ["c", "d", "e"]},
               {"trip-3", "transfer-stop", ["e", "f", "a"]},
               {"trip-4", "transfer-stop", ["a", "b", "c"]}
             ] = transfer_summary(transfers)

      assert %{"headsign" => "Headsign 2"} = hd(transfers)["trip"]
    end

    test "stops when a later trip repeats a stop list from the middle of the chain", %{
      conn: conn
    } do
      fixture =
        transfer_chain_fixture([
          ["garage", "a", "b"],
          ["b", "c", "a"],
          ["a", "b"],
          ["b", "c", "a"],
          ["a", "b"]
        ])

      stub_schedules_for_chain(fixture)

      conn = get(conn, "/api/schedules", %{trip_id: "trip-1"})

      assert [{"trip-2", _, _}, {"trip-3", _, _}, {"trip-4", _, ["b", "c", "a"]}] =
               json_response(conn, 200)["transfers"] |> transfer_summary()
    end

    test "limits transfers to 5 trips", %{conn: conn} do
      fixture = transfer_chain_fixture(Enum.map(1..10, &["stop-#{&1}", "stop-#{&1 + 1}"]))

      stub_schedules_for_chain(fixture)

      conn = get(conn, "/api/schedules", %{trip_id: "trip-1"})

      assert ["trip-2", "trip-3", "trip-4", "trip-5", "trip-6"] =
               json_response(conn, 200)["transfers"]
               |> transfer_summary()
               |> Enum.map(&elem(&1, 0))
    end

    test "stops the chain and logs when fetching a transfer trip fails", %{conn: conn} do
      fixture = transfer_chain_fixture([["a", "b"], ["b", "c"], ["c", "d"], ["d", "e"]])

      stub_schedules_for_chain(fixture, fail: ["trip-3"])

      {conn, log} =
        with_log([level: :warning], fn -> get(conn, "/api/schedules", %{trip_id: "trip-1"}) end)

      assert [{"trip-2", _, _}] = json_response(conn, 200)["transfers"] |> transfer_summary()
      assert log =~ "transfer trip fetch failed trip_id=trip-3 reason=:timeout"
    end

    @tag :capture_log
    test "returns an error if fetching the trip's schedules fails", %{conn: conn} do
      RepositoryMock
      |> expect(:schedules, fn _, _ -> {:error, :timeout} end)
      |> expect(:trips, 0, fn _, _ -> flunk("should not fall back to added trip lookup") end)

      conn = get(conn, "/api/schedules", %{trip_id: "trip-1"})

      assert %{"error" => "fetch_failed"} = json_response(conn, 500)
    end

    @tag :capture_log
    test "returns an error if fetching the added trip fails", %{conn: conn} do
      RepositoryMock
      |> expect(:schedules, fn _, _ -> ok_response([]) end)
      |> expect(:trips, fn _, _ -> {:error, :timeout} end)

      conn = get(conn, "/api/schedules", %{trip_id: "ADDED-1"})

      assert %{"error" => "fetch_failed"} = json_response(conn, 500)
    end

    test "ignores transfers which are not in-seat", %{conn: conn} do
      fixture = transfer_chain_fixture([["a", "b"], ["b", "c"]], :timed)

      stub_schedules_for_chain(fixture)

      conn = get(conn, "/api/schedules", %{trip_id: "trip-1"})

      assert %{"type" => "schedules", "transfers" => []} = json_response(conn, 200)
    end

    test "includes transfers from the representative trip for added trips", %{conn: conn} do
      added_trip = %MBTAV3API.Trip{id: "ADDED-1", route_pattern_id: "loop-0"}

      route_pattern =
        build(:route_pattern, id: "loop-0", representative_trip_id: "canonical-loop-0")

      representative_trip = %MBTAV3API.Trip{
        id: "canonical-loop-0",
        route_pattern_id: "loop-0",
        stop_ids: ["a", "b", "c"],
        from_trip_transfer_ids: ["transfer-1"]
      }

      transfer_1 = %MBTAV3API.Transfer{
        id: "transfer-1",
        transfer_type: :in_seat,
        from_trip_id: "canonical-loop-0",
        to_trip_id: "next-trip",
        from_stop_id: "c",
        to_stop_id: "c"
      }

      next_trip = %MBTAV3API.Trip{
        id: "next-trip",
        headsign: "A",
        route_pattern_id: "loop-1",
        stop_ids: ["c", "d", "a"],
        from_trip_transfer_ids: []
      }

      RepositoryMock
      |> expect(:schedules, fn _, _ -> ok_response([]) end)
      |> expect(:trips, fn [filter: [id: "ADDED-1"], include: _, fields: _], _ ->
        ok_response([added_trip], [route_pattern, representative_trip, transfer_1])
      end)
      |> expect(:trips, fn [
                             filter: [id: "next-trip"],
                             include: [:stops, :from_trip_transfers],
                             fields: [stop: []]
                           ],
                           _ ->
        ok_response([next_trip])
      end)

      conn = get(conn, "/api/schedules", %{trip_id: "ADDED-1"})

      assert %{
               "type" => "stop_ids",
               "stop_ids" => ["a", "b", "c"],
               "transfers" => [
                 %{
                   "trip" => %{
                     "id" => "next-trip",
                     "headsign" => "A",
                     "stop_ids" => ["c", "d", "a"]
                   },
                   "transfer_stop_id" => "c"
                 } = transfer
               ]
             } = json_response(conn, 200)

      refute Map.has_key?(transfer, "stop_ids")
    end

    test "does not crash if added trip has no route pattern", %{conn: conn} do
      added_trip = %MBTAV3API.Trip{
        id: "ADDED-1591579641",
        direction_id: 0,
        headsign: "Mattapan",
        route_pattern_id: nil,
        shape_id: "canonical-899_0005",
        stop_ids: nil
      }

      RepositoryMock
      |> expect(:schedules, fn [filter: [trip: _], include: _, sort: _], _ -> ok_response([]) end)
      |> expect(:trips, fn [filter: [id: _], include: _, fields: _], _ ->
        ok_response([added_trip])
      end)

      conn = get(conn, "/api/schedules", %{trip_id: added_trip.id})

      assert %{"type" => "unknown"} = json_response(conn, 200)
    end

    test "filters schedules in the past", %{conn: conn} do
      s1 =
        %MBTAV3API.Schedule{
          id: "schedule-60565179-70159-90",
          arrival_time: nil,
          departure_time: ~B[2024-03-13 08:07:00],
          drop_off_type: :regular,
          pick_up_type: :regular,
          stop_sequence: 90,
          route_id: "Green-C",
          stop_id: "70158",
          trip_id: "60565179"
        }

      s2 = %MBTAV3API.Schedule{
        id: "schedule-60565145-70158-90",
        arrival_time: ~B[2024-03-13 08:15:00],
        departure_time: nil,
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 90,
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565145"
      }

      s3 = %MBTAV3API.Schedule{
        id: "schedule-60565146-70158-90",
        arrival_time: ~B[2024-03-13 10:15:00],
        departure_time: ~B[2024-03-13 10:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 90,
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565146"
      }

      s4 = %MBTAV3API.Schedule{
        id: "schedule-60565147-70158-90",
        arrival_time: ~B[2024-03-13 11:15:00],
        departure_time: ~B[2024-03-13 11:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 90,
        route_id: "Green-C",
        stop_id: "70158",
        trip_id: "60565147"
      }

      t1 = build(:trip, id: s1.trip_id)
      t2 = build(:trip, id: s2.trip_id)
      t3 = build(:trip, id: s3.trip_id)
      t4 = build(:trip, id: s4.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{
            "Green-C" => build(:route, id: "Green-C", type: :light_rail)
          },
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-boyls",
                   date: ~D[2024-03-13]
                 ],
                 include: :trip
               ] = params

        ok_response([s1, s2, s3, s4], [t1, t2, t3, t4])
      end)

      conn =
        get(conn, "/api/schedules", %{
          stop_ids: "place-boyls",
          date_time: "2024-03-13T11:00:30-04:00"
        })

      assert %{
               "schedules" => [
                 %{
                   "arrival_time" => "2024-03-13T10:15:00-04:00",
                   "departure_time" => "2024-03-13T10:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565146-70158-90",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-C",
                   "stop_id" => "70158",
                   "stop_sequence" => 90,
                   "trip_id" => "60565146"
                 },
                 %{
                   "arrival_time" => "2024-03-13T11:15:00-04:00",
                   "departure_time" => "2024-03-13T11:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565147-70158-90",
                   "pick_up_type" => "regular",
                   "route_id" => "Green-C",
                   "stop_id" => "70158",
                   "stop_sequence" => 90,
                   "trip_id" => "60565147"
                 }
               ],
               "trips" => %{
                 "60565146" => %{},
                 "60565147" => %{}
               }
             } = json_response(conn, 200)
    end

    test "logs warning if route is missing for some reason", %{conn: conn} do
      s1 = %MBTAV3API.Schedule{
        id: "schedule-60565147-70158-90",
        arrival_time: ~B[2024-03-13 11:15:00],
        departure_time: ~B[2024-03-13 11:15:00],
        drop_off_type: :regular,
        pick_up_type: :regular,
        stop_sequence: 90,
        route_id: "MISSING",
        stop_id: "70158",
        trip_id: "60565147"
      }

      t1 = build(:trip, id: s1.trip_id)

      reassign_env(
        :mobile_app_backend,
        MobileAppBackend.GlobalDataCache.Module,
        GlobalDataCacheMock
      )

      GlobalDataCacheMock
      |> expect(:default_key, 2, fn -> :default_key end)
      |> expect(:get_data, 2, fn _ ->
        %{
          lines: %{},
          pattern_ids_by_stop: %{},
          routes: %{},
          route_patterns: %{},
          stops: %{},
          trips: %{}
        }
      end)

      RepositoryMock
      |> expect(:schedules, fn params, _opts ->
        assert [
                 filter: [
                   stop: "place-boyls",
                   date: ~D[2024-03-13]
                 ],
                 include: :trip
               ] = params

        ok_response([s1], [t1])
      end)

      set_log_level(:warning)

      {conn, log} =
        with_log(fn ->
          get(conn, "/api/schedules", %{
            stop_ids: "place-boyls",
            date_time: "2024-03-13T11:00:30-04:00"
          })
        end)

      assert %{
               "schedules" => [
                 %{
                   "arrival_time" => "2024-03-13T11:15:00-04:00",
                   "departure_time" => "2024-03-13T11:15:00-04:00",
                   "drop_off_type" => "regular",
                   "id" => "schedule-60565147-70158-90",
                   "pick_up_type" => "regular",
                   "route_id" => "MISSING",
                   "stop_id" => "70158",
                   "stop_sequence" => 90,
                   "trip_id" => "60565147"
                 }
               ],
               "trips" => %{
                 "60565147" => %{}
               }
             } = json_response(conn, 200)

      assert log =~ "global data is missing route MISSING"
    end
  end

  describe "build_transfers/3" do
    alias MBTAV3API.Transfer
    alias MobileAppBackendWeb.ScheduleController

    # Builds a fetch function for a chain of trips where each trip transfers in-seat to the next.
    # Each fetch sends {:fetched, trip_id} to the test process so call order can be asserted.
    defp chain_fetch_fn(stop_lists, opts \\ []) do
      failing_trip_ids = Keyword.get(opts, :fail, [])
      test_pid = self()

      steps =
        stop_lists
        |> Enum.with_index(1)
        |> Map.new(fn {stop_ids, index} ->
          trip_id = "trip-#{index}"

          next_transfer =
            if index < length(stop_lists), do: chain_transfer(index, index + 1)

          {trip_id,
           %{
             trip: %MBTAV3API.Trip{id: trip_id, headsign: "Headsign #{index}"},
             stop_ids: stop_ids,
             payload: %{schedules: Enum.map(stop_ids, &"schedule-#{trip_id}-#{&1}")},
             next_transfer: next_transfer
           }}
        end)

      fn trip_id ->
        send(test_pid, {:fetched, trip_id})

        cond do
          trip_id in failing_trip_ids -> {:error, :timeout}
          Map.has_key?(steps, trip_id) -> {:ok, steps[trip_id]}
          true -> {:error, :not_found}
        end
      end
    end

    defp chain_transfer(from_index, to_index) do
      %Transfer{
        id: "transfer-#{from_index}",
        transfer_type: :in_seat,
        from_trip_id: "trip-#{from_index}",
        to_trip_id: "trip-#{to_index}",
        from_stop_id: "from-stop-#{to_index}",
        to_stop_id: "to-stop-#{to_index}"
      }
    end

    defp fetched_trip_ids do
      receive do
        {:fetched, trip_id} -> [trip_id | fetched_trip_ids()]
      after
        0 -> []
      end
    end

    defp trip_ids(transfers), do: Enum.map(transfers, & &1.trip.id)

    test "returns no transfers without fetching when there is no first transfer" do
      fetch_fn = chain_fetch_fn([["a", "b"], ["b", "c"]])

      assert [] == ScheduleController.build_transfers(nil, ["a", "b"], fetch_fn)
      assert [] == fetched_trip_ids()
    end

    test "follows the chain until there are no more transfers" do
      fetch_fn = chain_fetch_fn([["a", "b"], ["b", "c"], ["c", "d"]])

      transfers = ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b"], fetch_fn)

      assert ["trip-2", "trip-3"] == trip_ids(transfers)
      assert ["trip-2", "trip-3"] == fetched_trip_ids()
    end

    test "builds each transfer from the trip, the transfer's to_stop_id, and the payload" do
      fetch_fn = chain_fetch_fn([["a", "b"], ["b", "c"]])

      assert [
               %{
                 trip: %MBTAV3API.Trip{id: "trip-2", headsign: "Headsign 2"},
                 transfer_stop_id: "to-stop-2",
                 schedules: ["schedule-trip-2-b", "schedule-trip-2-c"]
               }
             ] == ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b"], fetch_fn)
    end

    test "only merges payload keys that are present" do
      fetch_fn = fn "trip-2" ->
        {:ok,
         %{
           trip: %MBTAV3API.Trip{id: "trip-2", stop_ids: ["b", "c"]},
           stop_ids: ["b", "c"],
           payload: %{},
           next_transfer: nil
         }}
      end

      assert [%{trip: %MBTAV3API.Trip{id: "trip-2"}, transfer_stop_id: "to-stop-2"} = transfer] =
               ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b"], fetch_fn)

      assert [:transfer_stop_id, :trip] == transfer |> Map.keys() |> Enum.sort()
    end

    test "includes the first trip that repeats the starting stop list, then stops" do
      fetch_fn =
        chain_fetch_fn([
          ["a", "b", "c"],
          ["c", "d", "a"],
          ["a", "b", "c"],
          ["c", "d", "a"]
        ])

      transfers =
        ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b", "c"], fetch_fn)

      assert ["trip-2", "trip-3"] == trip_ids(transfers)
      assert ["trip-2", "trip-3"] == fetched_trip_ids()
    end

    test "includes the first trip that repeats a stop list from later in the chain, then stops" do
      fetch_fn =
        chain_fetch_fn([
          ["garage", "a", "b"],
          ["b", "c", "a"],
          ["a", "b"],
          ["b", "c", "a"],
          ["a", "b"]
        ])

      transfers =
        ScheduleController.build_transfers(chain_transfer(1, 2), ["garage", "a", "b"], fetch_fn)

      assert ["trip-2", "trip-3", "trip-4"] == trip_ids(transfers)
    end

    test "includes a next trip with the same stop list as the starting trip" do
      fetch_fn = chain_fetch_fn([["a", "b", "a"], ["a", "b", "a"], ["a", "b", "a"]])

      transfers =
        ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b", "a"], fetch_fn)

      assert ["trip-2"] == trip_ids(transfers)
    end

    test "does not treat stop lists with the same stops in a different order as repeats" do
      fetch_fn = chain_fetch_fn([["a", "b", "c"], ["c", "b", "a"], ["x", "y"]])

      transfers =
        ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b", "c"], fetch_fn)

      assert ["trip-2", "trip-3"] == trip_ids(transfers)
    end

    test "stops after 5 transfers" do
      fetch_fn = chain_fetch_fn(Enum.map(1..10, &["stop-#{&1}", "stop-#{&1 + 1}"]))

      transfers =
        ScheduleController.build_transfers(chain_transfer(1, 2), ["stop-1", "stop-2"], fetch_fn)

      assert ["trip-2", "trip-3", "trip-4", "trip-5", "trip-6"] == trip_ids(transfers)
      assert ["trip-2", "trip-3", "trip-4", "trip-5", "trip-6"] == fetched_trip_ids()
    end

    test "keeps earlier transfers and logs when a fetch fails" do
      fetch_fn =
        chain_fetch_fn([["a", "b"], ["b", "c"], ["c", "d"], ["d", "e"]], fail: ["trip-3"])

      {transfers, log} =
        with_log([level: :warning], fn ->
          ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b"], fetch_fn)
        end)

      assert ["trip-2"] == trip_ids(transfers)
      assert ["trip-2", "trip-3"] == fetched_trip_ids()
      assert log =~ "transfer trip fetch failed trip_id=trip-3 reason=:timeout"
    end

    @tag :capture_log
    test "returns no transfers when the first fetch fails" do
      fetch_fn = chain_fetch_fn([["a", "b"], ["b", "c"]], fail: ["trip-2"])

      assert [] == ScheduleController.build_transfers(chain_transfer(1, 2), ["a", "b"], fetch_fn)
    end
  end
end
