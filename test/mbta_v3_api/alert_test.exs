defmodule MBTAV3API.AlertTest do
  use ExUnit.Case

  import Mox
  import MobileAppBackend.Factory

  alias MBTAV3API.Alert
  alias MBTAV3API.Alert.ActivePeriod
  alias MBTAV3API.Alert.InformedEntity
  alias MBTAV3API.Alert.RecurrenceInfo
  alias MBTAV3API.JsonApi
  alias MobileAppBackend.GlobalDataCache
  import Test.Support.Helpers
  import Test.Support.Sigils

  setup :verify_on_exit!

  describe "active?/1" do
    test "true if in single active period" do
      assert Alert.active?(
               %Alert{
                 active_period: [
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 09:44:04],
                     end: ~B[2024-02-12 10:44:04]
                   }
                 ]
               },
               ~B[2024-02-12 09:44:28]
             )
    end

    test "false if outside single active period" do
      refute Alert.active?(
               %Alert{
                 active_period: [
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 09:45:04],
                     end: ~B[2024-02-12 09:45:10]
                   }
                 ]
               },
               ~B[2024-02-12 09:45:18]
             )
    end

    test "true if inside one of many active periods" do
      assert Alert.active?(
               %Alert{
                 active_period: [
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 09:00:00],
                     end: ~B[2024-02-12 10:00:00]
                   },
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 11:00:00],
                     end: ~B[2024-02-12 12:00:00]
                   }
                 ]
               },
               ~B[2024-02-12 11:22:33]
             )
    end

    test "false if outside each of many active periods" do
      refute Alert.active?(
               %Alert{
                 active_period: [
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 09:00:00],
                     end: ~B[2024-02-12 10:00:00]
                   },
                   %Alert.ActivePeriod{
                     start: ~B[2024-02-12 11:00:00],
                     end: ~B[2024-02-12 12:00:00]
                   }
                 ]
               },
               ~B[2024-02-12 10:20:30]
             )
    end
  end

  test "parse!/1" do
    assert Alert.parse!(%JsonApi.Item{
             id: "553407",
             attributes: %{
               "active_period" => [
                 %{"start" => "2024-02-12T11:49:00-05:00", "end" => "2024-02-12T14:26:40-05:00"}
               ],
               "cause" => "FIRE",
               "created_at" => "2024-02-12T11:48:33-05:00",
               "description" => "Description",
               "duration_certainty" => "ESTIMATED",
               "effect" => "DELAY",
               "header" => "Header",
               "informed_entity" => [
                 %{"activities" => ["BOARD", "EXIT", "RIDE"], "route" => "39", "route_type" => 3}
               ],
               "lifecycle" => "NEW",
               "severity" => 7,
               "reminder_times" => nil,
               "updated_at" => "2024-02-12T11:49:00-05:00"
             }
           }) == %Alert{
             id: "553407",
             active_period: [
               %Alert.ActivePeriod{start: ~B[2024-02-12 11:49:00], end: ~B[2024-02-12 14:26:40]}
             ],
             cause: :fire,
             created_at: ~B[2024-02-12 11:48:33],
             description: "Description",
             duration_certainty: :estimated,
             effect: :delay,
             header: "Header",
             informed_entity: [
               %Alert.InformedEntity{
                 activities: [:board, :exit, :ride],
                 route: "39",
                 route_type: :bus
               }
             ],
             lifecycle: :new,
             reminder_times: [],
             severity: 7,
             updated_at: ~B[2024-02-12 11:49:00]
           }
  end

  test "expands route type alerts" do
    reassign_env(
      :mobile_app_backend,
      MobileAppBackend.GlobalDataCache.Module,
      GlobalDataCacheMock
    )

    bus_routes = build_list(5, :route, type: :bus)
    lr_route = build(:route, type: :light_rail)
    hr_route = build(:route, type: :heavy_rail)
    cr_route = build(:route, type: :commuter_rail)
    ferry_route = build(:route, type: :ferry)

    GlobalDataCacheMock
    |> expect(:default_key, fn -> :default_key end)
    |> expect(:get_data, fn _ ->
      %{
        lines: %{},
        pattern_ids_by_stop: %{},
        routes:
          (bus_routes ++ [lr_route, hr_route, cr_route, ferry_route]) |> Map.new(&{&1.id, &1}),
        route_patterns: %{},
        stops: %{},
        trips: %{}
      }
    end)

    assert %Alert{informed_entity: ie} =
             Alert.parse!(%JsonApi.Item{
               attributes: %{
                 "active_period" => [],
                 "created_at" => "2026-01-26T09:43:00-05:00",
                 "informed_entity" => [
                   %{"activities" => ["BOARD", "EXIT", "RIDE"], "route_type" => 3}
                 ],
                 "lifecycle" => "NEW",
                 "reminder_times" => [],
                 "updated_at" => "2026-01-26T09:43:00-05:00"
               }
             })

    assert ie |> Enum.map(& &1.route) |> Enum.sort() ==
             bus_routes |> Enum.map(& &1.id) |> Enum.sort()
  end

  test "unexpected enum values fall back" do
    assert Alert.parse!(%JsonApi.Item{
             id: "553407",
             attributes: %{
               "active_period" => [
                 %{"start" => "2024-02-12T11:49:00-05:00", "end" => "2024-02-12T14:26:40-05:00"}
               ],
               "cause" => "ALIENS",
               "created_at" => "2024-02-12T11:48:00-05:00",
               "description" => "Description",
               "duration_certainty" => "BEYOND_MORTAL_COMPREHENSION",
               "effect" => "TELEPORTATION",
               "header" => "Header",
               "informed_entity" => [
                 %{"activities" => ["BOARD", "EXIT", "RIDE"], "route" => "39", "route_type" => 3}
               ],
               "lifecycle" => "NEW",
               "reminder_times" => ["2024-02-12T11:49:00-05:00"],
               "updated_at" => "2024-02-12T11:49:00-05:00"
             }
           }) == %Alert{
             id: "553407",
             active_period: [
               %Alert.ActivePeriod{start: ~B[2024-02-12 11:49:00], end: ~B[2024-02-12 14:26:40]}
             ],
             cause: :unknown_cause,
             created_at: ~B[2024-02-12 11:48:00],
             description: "Description",
             duration_certainty: :unknown,
             effect: :unknown_effect,
             header: "Header",
             informed_entity: [
               %Alert.InformedEntity{
                 activities: [:board, :exit, :ride],
                 route: "39",
                 route_type: :bus
               }
             ],
             lifecycle: :new,
             reminder_times: [~B[2024-02-12 11:49:00]],
             updated_at: ~B[2024-02-12 11:49:00]
           }
  end

  test "collapses adjacent active periods" do
    assert Alert.parse!(%JsonApi.Item{
             id: "630418",
             attributes: %{
               "active_period" => [
                 %{"start" => "2025-03-28T03:00:00-04:00", "end" => "2025-03-29T02:59:00-04:00"},
                 %{"start" => "2025-03-29T03:00:00-04:00", "end" => "2025-03-30T02:59:00-04:00"},
                 %{"start" => "2025-03-30T03:00:00-04:00", "end" => "2025-03-31T02:59:00-04:00"},
                 %{"start" => "2025-03-31T03:00:00-04:00", "end" => "2025-04-01T02:59:00-04:00"},
                 %{"start" => "2025-04-01T03:00:00-04:00", "end" => "2025-04-02T02:59:00-04:00"},
                 %{"start" => "2025-04-02T03:00:00-04:00", "end" => "2025-04-03T02:59:00-04:00"},
                 %{"start" => "2025-04-03T03:00:00-04:00", "end" => "2025-04-04T02:59:00-04:00"},
                 %{"start" => "2025-04-04T03:00:00-04:00", "end" => "2025-04-05T02:59:00-04:00"},
                 %{"start" => "2025-04-05T03:00:00-04:00", "end" => "2025-04-06T02:59:00-04:00"},
                 %{"start" => "2025-04-06T03:00:00-04:00", "end" => "2025-04-07T02:59:00-04:00"},
                 %{"start" => "2025-04-07T03:00:00-04:00", "end" => "2025-04-08T02:59:00-04:00"},
                 %{"start" => "2025-04-08T03:00:00-04:00", "end" => "2025-04-09T02:59:00-04:00"},
                 %{"start" => "2025-04-09T03:00:00-04:00", "end" => "2025-04-10T02:59:00-04:00"},
                 %{"start" => "2025-04-10T03:00:00-04:00", "end" => "2025-04-11T02:59:00-04:00"},
                 %{"start" => "2025-04-11T03:00:00-04:00", "end" => "2025-04-12T02:59:00-04:00"},
                 %{"start" => "2025-04-12T03:00:00-04:00", "end" => "2025-04-13T02:59:00-04:00"},
                 %{"start" => "2025-04-13T03:00:00-04:00", "end" => "2025-04-14T02:59:00-04:00"},
                 %{"start" => "2025-04-14T03:00:00-04:00", "end" => "2025-04-15T02:59:00-04:00"},
                 %{"start" => "2025-04-15T03:00:00-04:00", "end" => "2025-04-16T02:59:00-04:00"},
                 %{"start" => "2025-04-16T03:00:00-04:00", "end" => "2025-04-17T02:59:00-04:00"},
                 %{"start" => "2025-04-17T03:00:00-04:00", "end" => "2025-04-18T02:59:00-04:00"},
                 %{"start" => "2025-04-18T03:00:00-04:00", "end" => "2025-04-19T02:59:00-04:00"},
                 %{"start" => "2025-04-19T03:00:00-04:00", "end" => "2025-04-20T02:59:00-04:00"},
                 %{"start" => "2025-04-20T03:00:00-04:00", "end" => "2025-04-21T02:59:00-04:00"},
                 %{"start" => "2025-04-21T03:00:00-04:00", "end" => "2025-04-22T02:59:00-04:00"},
                 %{"start" => "2025-04-22T03:00:00-04:00", "end" => "2025-04-23T02:59:00-04:00"},
                 %{"start" => "2025-04-23T03:00:00-04:00", "end" => "2025-04-24T02:59:00-04:00"},
                 %{"start" => "2025-04-24T03:00:00-04:00", "end" => "2025-04-25T02:59:00-04:00"},
                 %{"start" => "2025-04-25T03:00:00-04:00", "end" => "2025-04-26T02:59:00-04:00"},
                 %{"start" => "2025-04-26T03:00:00-04:00", "end" => "2025-04-27T02:59:00-04:00"},
                 %{"start" => "2025-04-27T03:00:00-04:00", "end" => "2025-04-28T02:59:00-04:00"},
                 %{"start" => "2025-04-28T03:00:00-04:00", "end" => "2025-04-29T02:59:00-04:00"},
                 %{"start" => "2025-04-29T03:00:00-04:00", "end" => "2025-04-30T02:59:00-04:00"},
                 %{"start" => "2025-04-30T03:00:00-04:00", "end" => "2025-05-01T02:59:00-04:00"},
                 %{"start" => "2025-05-01T03:00:00-04:00", "end" => "2025-05-02T02:59:00-04:00"},
                 %{"start" => "2025-05-02T03:00:00-04:00", "end" => "2025-05-03T02:59:00-04:00"},
                 %{"start" => "2025-05-03T03:00:00-04:00", "end" => "2025-05-04T02:59:00-04:00"},
                 %{"start" => "2025-05-04T03:00:00-04:00", "end" => "2025-05-05T02:59:00-04:00"},
                 %{"start" => "2025-05-05T03:00:00-04:00", "end" => "2025-05-06T02:59:00-04:00"},
                 %{"start" => "2025-05-06T03:00:00-04:00", "end" => "2025-05-07T02:59:00-04:00"},
                 %{"start" => "2025-05-07T03:00:00-04:00", "end" => "2025-05-08T02:59:00-04:00"},
                 %{"start" => "2025-05-08T03:00:00-04:00", "end" => "2025-05-09T02:59:00-04:00"},
                 %{"start" => "2025-05-09T03:00:00-04:00", "end" => "2025-05-10T02:59:00-04:00"},
                 %{"start" => "2025-05-10T03:00:00-04:00", "end" => "2025-05-11T02:59:00-04:00"},
                 %{"start" => "2025-05-11T03:00:00-04:00", "end" => "2025-05-12T02:59:00-04:00"}
               ],
               "cause" => "CONSTRUCTION",
               "created_at" => "2025-03-17T15:17:11-04:00",
               "description" => "Description",
               "duration_certainty" => "KNOWN",
               "effect" => "STOP_CLOSURE",
               "header" => "Header",
               "informed_entity" => [
                 %{
                   "activities" => ["BOARD", "EXIT"],
                   "route" => "47",
                   "route_type" => 3,
                   "stop" => "1123"
                 }
               ],
               "lifecycle" => "NEW",
               "reminder_times" => [],
               "severity" => 5,
               "updated_at" => "2025-03-17T15:17:11-04:00"
             }
           }) == %Alert{
             id: "630418",
             active_period: [
               %Alert.ActivePeriod{start: ~B[2025-03-28 03:00:00], end: ~B[2025-05-12 02:59:00]}
             ],
             cause: :construction,
             created_at: ~B[2025-03-17 15:17:11],
             description: "Description",
             duration_certainty: :known,
             effect: :stop_closure,
             header: "Header",
             informed_entity: [
               %Alert.InformedEntity{
                 activities: [:board, :exit],
                 route: "47",
                 route_type: :bus,
                 stop: "1123"
               }
             ],
             lifecycle: :new,
             severity: 5,
             reminder_times: [],
             updated_at: ~B[2025-03-17 15:17:11]
           }
  end

  test "alert significance is set properly" do
    for effect <- [
          :access_issue,
          :additional_service,
          :amber_alert,
          :bike_issue,
          :cancellation,
          :delay,
          :detour,
          :dock_closure,
          :dock_issue,
          :elevator_closure,
          :escalator_closure,
          :extra_service,
          :facility_issue,
          :modified_service,
          :no_service,
          :other_effect,
          :parking_closure,
          :parking_issue,
          :policy_change,
          :schedule_change,
          :service_change,
          :shuttle,
          :snow_route,
          :station_closure,
          :station_issue,
          :stop_closure,
          :stop_move,
          :stop_moved,
          :stop_shoveling,
          :summary,
          :suspension,
          :track_change,
          :unknown_effect
        ] do
      inherently_stop_specific =
        effect in [:dock_closure, :dock_issue, :station_closure, :station_issue, :stop_closure]

      specified_stops_options = if inherently_stop_specific, do: [true], else: [false, true]

      for specified_stops <- specified_stops_options do
        alert =
          build(:alert,
            effect: effect,
            severity: 1,
            informed_entity: [%InformedEntity{stop: if(specified_stops, do: "stop")}]
          )

        expected_significance =
          case effect do
            :detour -> if specified_stops, do: :major, else: :secondary
            :dock_closure -> :major
            :elevator_closure -> :accessibility
            :parking_closure -> :parking
            :parking_issue -> :parking
            :service_change -> :secondary
            :shuttle -> :major
            :snow_route -> if specified_stops, do: :major, else: :secondary
            :station_closure -> :major
            :stop_closure -> :major
            :suspension -> :major
            :cancellation -> :secondary
            _ -> nil
          end

        actual_significance = Alert.significance(alert)

        assert actual_significance == expected_significance,
               Enum.join(
                 [
                   "significance for effect",
                   effect,
                   if(specified_stops, do: "with", else: "without"),
                   "specified stops: expected",
                   inspect(expected_significance),
                   "but was",
                   actual_significance
                 ],
                 " "
               )
      end
    end
  end

  test "alert significance for delay alerts" do
    subway_delay_severe =
      build(:alert,
        effect: :delay,
        severity: 10,
        informed_entity: [%InformedEntity{route_type: :light_rail, stop: "stop"}]
      )

    cr_delay_severe =
      build(:alert,
        effect: :delay,
        severity: 10,
        informed_entity: [%InformedEntity{route_type: :commuter_rail, stop: "stop"}]
      )

    ferry_delay_severe =
      build(:alert,
        effect: :delay,
        severity: 10,
        informed_entity: [%InformedEntity{route_type: :ferry, stop: "stop"}]
      )

    subway_delay_not_severe =
      build(:alert,
        effect: :delay,
        severity: 0,
        informed_entity: [%InformedEntity{route_type: :light_rail, stop: "stop"}]
      )

    bus_delay_severe =
      build(:alert,
        effect: :delay,
        severity: 10,
        informed_entity: [%InformedEntity{route_type: :bus, stop: "stop"}]
      )

    single_tracking_delay_info =
      build(:alert,
        cause: :single_tracking,
        effect: :delay,
        severity: 1
      )

    assert Alert.significance(subway_delay_severe) == :minor
    assert Alert.significance(cr_delay_severe) == :minor
    assert Alert.significance(ferry_delay_severe) == :minor
    assert Alert.significance(single_tracking_delay_info) == :minor
    assert Alert.significance(subway_delay_not_severe) == nil
    assert Alert.significance(bus_delay_severe) == nil
  end

  describe "trip_ids/1" do
    test "returns trip ids when alert has any" do
      assert ["1", "2"] =
               Alert.trip_ids(
                 build(:alert,
                   effect: :delay,
                   severity: 10,
                   informed_entity: [
                     %InformedEntity{trip: "1"},
                     %InformedEntity{trip: "1"},
                     %InformedEntity{trip: "2"},
                     %InformedEntity{trip: nil, stop: "stop"}
                   ]
                 )
               )
    end

    test "returns empty list when no trips" do
      assert [] =
               Alert.trip_ids(
                 build(:alert,
                   effect: :delay,
                   severity: 10,
                   informed_entity: [%InformedEntity{route_type: :light_rail, stop: "stop"}]
                 )
               )
    end

    test "for a list of alerts" do
      assert ["1", "2"] =
               Alert.trip_ids([
                 build(:alert,
                   effect: :delay,
                   severity: 10,
                   informed_entity: [
                     %InformedEntity{trip: "1"},
                     %InformedEntity{trip: nil, stop: "stop"}
                   ]
                 ),
                 build(:alert,
                   effect: :delay,
                   severity: 10,
                   informed_entity: [
                     %InformedEntity{trip: "2"},
                     %InformedEntity{trip: "1"}
                   ]
                 )
               ])
    end
  end

  describe "recurrence_range/1" do
    test "daily on all days in range" do
      today =
        Date.new!(2026, 4, 13)
        |> DateTime.new!(Time.new!(3, 0, 0), "America/New_York")
        |> Util.DateTime.datetime_to_gtfs()

      nine_pm = ~T[21:00:00]
      end_of_service = ~T[03:00:00]

      alert =
        build(:alert,
          duration_certainty: :known,
          active_period:
            for days_forward <- 0..5 do
              %ActivePeriod{
                start: DateTime.new!(Date.add(today, days_forward), nine_pm, "America/New_York"),
                end:
                  DateTime.new!(
                    Date.add(today, days_forward + 1),
                    end_of_service,
                    "America/New_York"
                  )
              }
            end
        )

      recurrence = %Alert.RecurrenceInfo{
        start: DateTime.new!(today, nine_pm, "America/New_York"),
        end: DateTime.new!(Date.add(today, 6), end_of_service, "America/New_York"),
        days: MapSet.new(1..6),
        end_day_known: true
      }

      assert Alert.recurrence_range(alert) == recurrence
      assert RecurrenceInfo.daily(recurrence)
    end

    test "selects specific days" do
      selected_days = MapSet.new([1, 2])
      today = "America/New_York" |> DateTime.now!() |> Util.DateTime.datetime_to_gtfs()
      nine_pm = ~T[21:00:00]
      end_of_service = ~T[03:00:00]

      alert =
        build(:alert,
          duration_certainty: :known,
          active_period:
            0..14
            |> Enum.map(&Date.add(today, &1))
            |> Enum.filter(&MapSet.member?(selected_days, Date.day_of_week(&1)))
            |> Enum.map(fn service_date ->
              %ActivePeriod{
                start: DateTime.new!(service_date, nine_pm, "America/New_York"),
                end:
                  DateTime.new!(
                    Date.add(service_date, 1),
                    end_of_service,
                    "America/New_York"
                  )
              }
            end)
        )

      recurrence = %Alert.RecurrenceInfo{
        start: List.first(alert.active_period).start,
        end: List.last(alert.active_period).end,
        days: selected_days,
        end_day_known: true
      }

      assert Alert.recurrence_range(alert) == recurrence
      refute RecurrenceInfo.daily(recurrence)
    end

    test "recurrence range end unknown" do
      today =
        Date.new!(2026, 4, 13)
        |> DateTime.new!(Time.new!(3, 0, 0), "America/New_York")
        |> Util.DateTime.datetime_to_gtfs()

      nine_am = ~T[09:00:00]
      end_of_service = ~T[03:00:00]

      alert =
        build(:alert,
          duration_certainty: :unknown,
          active_period:
            for days_forward <- 0..5 do
              %ActivePeriod{
                start: DateTime.new!(Date.add(today, days_forward), nine_am, "America/New_York"),
                end:
                  DateTime.new!(
                    Date.add(today, days_forward + 1),
                    end_of_service,
                    "America/New_York"
                  )
              }
            end
        )

      recurrence = %Alert.RecurrenceInfo{
        start: DateTime.new!(today, nine_am, "America/New_York"),
        end: DateTime.new!(Date.add(today, 6), end_of_service, "America/New_York"),
        days: MapSet.new(1..6),
        end_day_known: false
      }

      assert Alert.recurrence_range(alert) == recurrence
      assert RecurrenceInfo.daily(recurrence)
    end

    test "two sets of continuous week days" do
      alert =
        build(:alert,
          duration_certainty: :known,
          active_period: [
            %ActivePeriod{
              start:
                DateTime.new!(Date.new!(2026, 4, 22), Time.new!(3, 0, 0), "America/New_York"),
              end: DateTime.new!(Date.new!(2026, 4, 25), Time.new!(3, 0, 0), "America/New_York")
            },
            %ActivePeriod{
              start:
                DateTime.new!(Date.new!(2026, 4, 27), Time.new!(3, 0, 0), "America/New_York"),
              end: DateTime.new!(Date.new!(2026, 5, 1), Time.new!(3, 0, 0), "America/New_York")
            }
          ]
        )

      recurrence = %Alert.RecurrenceInfo{
        start: DateTime.new!(Date.new!(2026, 4, 22), Time.new!(3, 0, 0), "America/New_York"),
        end: DateTime.new!(Date.new!(2026, 5, 1), Time.new!(3, 0, 0), "America/New_York"),
        days: MapSet.new(1..5),
        end_day_known: true
      }

      assert Alert.recurrence_range(alert) == recurrence
      refute RecurrenceInfo.daily(recurrence)
    end
  end

  test "alert can notify based on timeframe and closed status" do
    alert_start = DateTime.now!("America/New_York")
    alert_end = DateTime.add(alert_start, 2, :hour)

    open_alert =
      build(:alert,
        effect: :suspension,
        active_period: [%Alert.ActivePeriod{start: alert_start, end: alert_end}]
      )

    closed_alert =
      build(:alert,
        effect: :suspension,
        active_period: [%Alert.ActivePeriod{start: alert_start, end: alert_end}],
        closed_timestamp: alert_end,
        last_push_notification_timestamp: alert_end
      )

    assert Alert.can_notify?(open_alert, DateTime.add(alert_start, -25, :hour)) == false
    assert Alert.can_notify?(open_alert, DateTime.add(alert_start, -12, :hour)) == true
    assert Alert.can_notify?(open_alert, alert_start) == true
    assert Alert.can_notify?(open_alert, DateTime.add(alert_end, 1, :minute)) == false
    assert Alert.can_notify?(closed_alert, DateTime.add(alert_end, 1, :minute)) == true
  end

  test "alert all clear returns correctly" do
    alert_start = DateTime.now!("America/New_York")
    alert_end = DateTime.add(alert_start, 2, :hour)

    alert =
      build(:alert,
        effect: :suspension,
        active_period: [%Alert.ActivePeriod{start: alert_start, end: alert_end}],
        closed_timestamp: alert_end,
        last_push_notification_timestamp: alert_end
      )

    assert Alert.all_clear?(alert) == true
  end

  test "filter filters alerts to matching stops routes and directions" do
    route = build(:route)
    stop = build(:stop)

    alert_match =
      build(:alert,
        informed_entity: [
          %InformedEntity{activities: [:board], route: route.id, stop: stop.id, direction_id: 0}
        ]
      )

    alert_match_no_direction =
      build(:alert,
        informed_entity: [
          %InformedEntity{activities: [:board], route: route.id, stop: stop.id, direction_id: nil}
        ]
      )

    alert_different_route =
      build(:alert,
        informed_entity: [
          %InformedEntity{
            activities: [:board],
            route: "other_route",
            stop: stop.id,
            direction_id: 0
          }
        ]
      )

    alert_different_stop =
      build(:alert,
        informed_entity: [
          %InformedEntity{
            activities: [:board],
            route: route.id,
            stop: "other_stop",
            direction_id: 0
          }
        ]
      )

    alert_different_direction =
      build(:alert,
        informed_entity: [
          %InformedEntity{activities: [:board], route: route.id, stop: stop.id, direction_id: 1}
        ]
      )

    filtered_list =
      Alert.applicable_alerts(
        [
          alert_match,
          alert_match_no_direction,
          alert_different_route,
          alert_different_stop,
          alert_different_direction
        ],
        0,
        [route.id],
        [stop.id],
        nil
      )

    assert filtered_list == [alert_match, alert_match_no_direction]
  end

  test "filters applicable alerts" do
    stop = build(:stop)
    route = build(:route)

    valid_alert =
      build(:alert,
        effect: :suspension,
        informed_entity: [
          %InformedEntity{
            activities: ~w(board exit ride)a,
            route: route.id,
            route_type: route.type,
            stop: stop.id
          }
        ]
      )

    invalid_alert =
      build(:alert,
        effect: :suspension,
        informed_entity: [
          %InformedEntity{
            activities: ~w(exit ride)a,
            route: "wrong",
            route_type: route.type,
            stop: "wrong"
          }
        ]
      )

    assert Alert.applicable_alerts([valid_alert, invalid_alert], nil, [route.id], [stop.id], nil) ==
             [valid_alert]
  end

  test "filters out alerts without board activity" do
    stop = build(:stop)
    route = build(:route)

    alert =
      build(:alert,
        effect: :suspension,
        informed_entity: [
          %InformedEntity{
            activities: ~w(exit ride)a,
            route: route.id,
            route_type: route.type,
            stop: stop.id
          }
        ]
      )

    assert Alert.applicable_alerts([alert], nil, [route.id], [stop.id], nil) == []
  end

  test "filters out alerts with non-matching route ID" do
    stop = build(:stop)
    route = build(:route)

    alert =
      build(:alert,
        effect: :suspension,
        informed_entity: [
          %InformedEntity{
            activities: ~w(board exit ride)a,
            route: "not matching",
            route_type: route.type,
            stop: stop.id
          }
        ]
      )

    assert Alert.applicable_alerts([alert], nil, [route.id], [stop.id], nil) == []
  end

  test "filters out alerts with non-matching stop ID" do
    stop = build(:stop)
    route = build(:route)

    alert =
      build(:alert,
        effect: :suspension,
        informed_entity: [
          %InformedEntity{
            activities: ~w(board exit ride)a,
            route: route.id,
            route_type: route.type,
            stop: "not matching"
          }
        ]
      )

    assert Alert.applicable_alerts([alert], nil, [route.id], [stop.id], nil) == []
  end

  test "downstreamAlerts returns alerts for first downstream alerting stop" do
    route = build(:route)
    target_stop = build(:stop)
    stop_with_board_alert = build(:stop)
    [first_stop_with_ride_alert, second_stop_with_ride_alert] = build_pair(:stop)

    alert_ride_target_stop =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:ride],
            direction_id: 0,
            route: route.id,
            stop: target_stop.id
          }
        ]
      )

    alert_board =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:board],
            direction_id: 0,
            route: route.id,
            stop: stop_with_board_alert.id
          }
        ]
      )

    first_ride_alert =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:ride],
            route: route.id,
            stop: first_stop_with_ride_alert.id
          }
        ]
      )

    second_ride_alert =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:ride],
            route: route.id,
            stop: second_stop_with_ride_alert.id
          }
        ]
      )

    trip =
      build(:trip,
        direction_id: 0,
        route_id: route.id,
        stop_ids: [
          target_stop.id,
          stop_with_board_alert.id,
          first_stop_with_ride_alert.id,
          second_stop_with_ride_alert.id
        ]
      )

    downstream_alerts =
      Alert.downstream_alerts(
        [alert_ride_target_stop, alert_board, first_ride_alert, second_ride_alert],
        trip,
        [target_stop.id]
      )

    assert downstream_alerts == [first_ride_alert]
  end

  test "downstreamAlerts excludes alerts affecting the target stop" do
    route = build(:route)
    target_stop = build(:stop)
    [downstream_stop1, downstream_stop2] = build_pair(:stop)

    alert_all_stops =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:board, :ride],
            direction_id: 0,
            route: route.id,
            stop: target_stop.id
          },
          %InformedEntity{
            activities: [:board, :ride],
            direction_id: 0,
            route: route.id,
            stop: downstream_stop1.id
          },
          %InformedEntity{
            activities: [:board, :ride],
            direction_id: 0,
            route: route.id,
            stop: downstream_stop2.id
          }
        ]
      )

    alert_downstream2_only =
      build(:alert,
        effect: :service_change,
        informed_entity: [
          %InformedEntity{
            activities: [:ride],
            direction_id: 0,
            route: route.id,
            stop: downstream_stop2.id
          }
        ]
      )

    trip =
      build(:trip,
        direction_id: 0,
        route_id: route.id,
        stop_ids: [target_stop.id, downstream_stop1.id, downstream_stop2.id]
      )

    downstream_alerts =
      Alert.downstream_alerts([alert_all_stops, alert_downstream2_only], trip, [target_stop.id])

    assert downstream_alerts == [alert_downstream2_only]
  end

  test "downstreamAlerts ignores alert without stops specified" do
    route = build(:route)
    [target_stop, next_stop] = build_pair(:stop)

    alert =
      build(:alert,
        effect: :service_change,
        informed_entity: [%InformedEntity{activities: [:board], route: route.id}]
      )

    trip =
      build(:trip, direction_id: 0, route_id: route.id, stop_ids: [target_stop.id, next_stop.id])

    downstream_alerts = Alert.downstream_alerts([alert], trip, [target_stop.id])
    assert downstream_alerts == []
  end

  test "elevatorAlerts matches relevant accessibility alerts" do
    stop = build(:stop)

    elevator_alert =
      build(:alert,
        effect: :elevator_closure,
        informed_entity: [%InformedEntity{activities: [:using_wheelchair], stop: stop.id}]
      )

    service_alert =
      build(:alert,
        effect: :no_service,
        informed_entity: [%InformedEntity{activities: [:board], stop: stop.id}]
      )

    assert Alert.elevator_alerts([service_alert, elevator_alert], [stop.id]) == [elevator_alert]
  end

  test "parking_alerts matches parking closure and issue alerts" do
    stop = build(:stop)

    parking_closure =
      build(:alert,
        effect: :parking_closure,
        informed_entity: [%InformedEntity{stop: stop.id}]
      )

    parking_issue =
      build(:alert,
        effect: :parking_issue,
        informed_entity: [%InformedEntity{stop: stop.id}]
      )

    other_effect =
      build(:alert,
        effect: :delay,
        informed_entity: [%InformedEntity{stop: stop.id}]
      )

    other_stop =
      build(:alert,
        effect: :parking_issue,
        informed_entity: [%InformedEntity{stop: "other"}]
      )

    assert Alert.parking_alerts([parking_closure, parking_issue, other_effect, other_stop], [
             stop.id
           ]) == [
             parking_closure,
             parking_issue
           ]
  end

  test "alertsDownstreamForPatterns returns alert for downstream stop" do
    Mox.stub_with(MobileAppBackend.HTTPMock, Test.Support.HTTPStub)
    global_data = GlobalDataCache.get_data()

    route_pattern_ashmont = global_data.route_patterns["Red-1-0"]
    route_pattern_braintree = global_data.route_patterns["Red-3-0"]
    route_pattern_alewife = global_data.route_patterns["Red-3-1"]

    shawmut_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70091"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70092"}
        ]
      )

    ashmont_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70093"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70094"}
        ]
      )

    alewife_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70061"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "Alewife-01"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "Alewife-02"}
        ]
      )

    park_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70075"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70076"}
        ]
      )

    southbound_downstream_alerts =
      Alert.alerts_downstream_for_patterns(
        [ashmont_shuttle_alert, shawmut_shuttle_alert, park_shuttle_alert, alewife_shuttle_alert],
        [route_pattern_ashmont, route_pattern_braintree],
        ["place-pktrm", "70075", "70076"],
        global_data.trips
      )

    assert southbound_downstream_alerts == [shawmut_shuttle_alert]

    northbound_downstream_alerts =
      Alert.alerts_downstream_for_patterns(
        [ashmont_shuttle_alert, shawmut_shuttle_alert, park_shuttle_alert, alewife_shuttle_alert],
        [route_pattern_alewife],
        ["place-pktrm", "70075", "70076"],
        global_data.trips
      )

    assert northbound_downstream_alerts == [alewife_shuttle_alert]
  end

  test "alertsDownstreamForPatterns returns empty list when representative trip is missing" do
    Mox.stub_with(MobileAppBackend.HTTPMock, Test.Support.HTTPStub)
    global_data = GlobalDataCache.get_data()

    route_pattern_ashmont = global_data.route_patterns["Red-1-0"]
    route_pattern_braintree = global_data.route_patterns["Red-3-0"]

    shawmut_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70091"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70092"}
        ]
      )

    ashmont_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70093"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70094"}
        ]
      )

    alewife_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70061"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "Alewife-01"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "Alewife-02"}
        ]
      )

    park_shuttle_alert =
      build(:alert,
        effect: :shuttle,
        informed_entity: [
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70075"},
          %InformedEntity{activities: [:board, :ride], route: "Red", stop: "70076"}
        ]
      )

    downstream_alerts =
      Alert.alerts_downstream_for_patterns(
        [ashmont_shuttle_alert, shawmut_shuttle_alert, park_shuttle_alert, alewife_shuttle_alert],
        [route_pattern_ashmont, route_pattern_braintree],
        ["place-pktrm", "70075", "70076"],
        %{}
      )

    assert downstream_alerts == []
  end

  describe "marked_as_should_notify?/1" do
    test "returns true if last_push_notification_timestamp is not nil" do
      alert = build(:alert, last_push_notification_timestamp: ~B[2025-04-10 03:00:00])
      assert Alert.marked_as_should_notify?(alert)
    end

    test "returns true if reminder_times is not empty" do
      alert =
        build(:alert,
          last_push_notification_timestamp: nil,
          reminder_times: [~B[2025-04-10 03:00:00]]
        )

      assert Alert.marked_as_should_notify?(alert)
    end

    test "returns false if last_push_notification_timestamp is nil and no reminder times" do
      alert = build(:alert, last_push_notification_timestamp: nil, reminder_times: [])
      refute Alert.marked_as_should_notify?(alert)
    end
  end

  describe "shown_downstream?/1" do
    test "returns false for parking alerts" do
      refute Alert.shown_downstream?(build(:alert, effect: :parking_closure))
      refute Alert.shown_downstream?(build(:alert, effect: :parking_issue))
    end

    test "returns true for other alerts" do
      assert Alert.shown_downstream?(build(:alert, effect: :suspension))
    end
  end
end
