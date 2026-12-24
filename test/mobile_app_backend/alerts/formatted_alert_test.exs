defmodule MobileAppBackend.Alerts.FormattedAlertTest do
  use ExUnit.Case, async: true
  import MobileAppBackend.Factory
  import Test.Support.Sigils
  alias MobileAppBackend.Alerts.AlertSummary

  alias MobileAppBackend.Alerts.AlertSummary.{
    Location,
    Recurrence,
    Timeframe,
    TripShuttle,
    TripSpecific,
    Unknown
  }

  alias MobileAppBackend.Alerts.FormattedAlert

  test "summary/2 names the parking facility" do
    alert = build(:alert, effect: :parking_issue)

    alert_summary = %AlertSummary.Standard{
      effect: alert.effect,
      location: %Location.SingleFacility{facility_name: "Ayer Garage"}
    }

    assert "Parking issue at Ayer Garage" ==
             FormattedAlert.summary(
               %FormattedAlert{alert: alert, alert_summary: alert_summary},
               "en"
             )
  end

  describe "summary/2 all_clear" do
    test "all clear with single active alert" do
      alert = build(:alert, effect: :detour)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SuccessiveStops{
          start_stop_name: "Oak Grove",
          end_stop_name: "North Station"
        },
        other_active_alerts: [],
        effect: alert.effect
      }

      assert "All clear: Normal service has resumed." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear whole route" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.WholeRoute{route_type: :heavy_rail, route_label: "Red Line"},
        other_active_alerts: [%AlertSummary.OtherActiveAlert{effect: :delay}],
        effect: alert.effect
      }

      assert "Update: Suspension has ended on Red Line. Delays are still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear successive stops" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SuccessiveStops{
          start_stop_name: "Oak Grove",
          end_stop_name: "North Station"
        },
        other_active_alerts: [%AlertSummary.OtherActiveAlert{effect: :detour}],
        effect: alert.effect
      }

      assert "Update: Suspension has ended from Oak Grove to North Station. Detour is still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear single stop" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SingleStop{
          stop_name: "Ruggles"
        },
        other_active_alerts: [%AlertSummary.OtherActiveAlert{effect: :detour}],
        effect: alert.effect
      }

      assert "Update: Suspension has ended at Ruggles. Detour is still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear station closure" do
      alert = build(:alert, effect: :station_closure)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SingleStop{
          stop_name: "Oak Grove"
        },
        other_active_alerts: [%AlertSummary.OtherActiveAlert{effect: :shuttle}],
        effect: alert.effect
      }

      assert "Update: Train service has resumed at Oak Grove. Shuttle buses are still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear track change" do
      alert = build(:alert, effect: :track_change)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SuccessiveStops{
          start_stop_name: "Oak Grove",
          end_stop_name: "North Station"
        },
        other_active_alerts: [%AlertSummary.OtherActiveAlert{effect: :detour}],
        effect: alert.effect
      }

      assert "Update: Track change has ended from Oak Grove to North Station. Detour is still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear includes location of other alert with the same effect" do
      alert = build(:alert, effect: :station_closure)

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SingleStop{stop_name: "Oak Grove"},
        other_active_alerts: [
          %AlertSummary.OtherActiveAlert{
            effect: :station_closure,
            location: %Location.SingleStop{stop_name: "Malden Center"}
          }
        ],
        effect: alert.effect
      }

      assert "Update: Train service has resumed at Oak Grove. Station closure is still in effect at Malden Center." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear omits location of other alert with a different effect" do
      alert = build(:alert, effect: :delay)

      alert_summary = %AlertSummary.AllClear{
        location: nil,
        other_active_alerts: [
          %AlertSummary.OtherActiveAlert{
            effect: :shuttle,
            location: %Location.SuccessiveStops{
              start_stop_name: "Kenmore",
              end_stop_name: "Copley"
            }
          }
        ],
        effect: alert.effect
      }

      assert "Update: Delays have ended. Shuttle buses are still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear includes location of other plural alert with the same effect" do
      alert =
        build(:alert,
          effect: :shuttle,
          informed_entity: [
            %MBTAV3API.Alert.InformedEntity{
              activities: [:board, :exit, :ride],
              route: "Green-C",
              route_type: :light_rail
            }
          ]
        )

      alert_summary = %AlertSummary.AllClear{
        location: %Location.SuccessiveStops{
          start_stop_name: "Cleveland Circle",
          end_stop_name: "Coolidge Corner"
        },
        other_active_alerts: [
          %AlertSummary.OtherActiveAlert{
            effect: :shuttle,
            location: %Location.SuccessiveStops{
              start_stop_name: "Kenmore",
              end_stop_name: "Copley"
            }
          }
        ],
        effect: alert.effect
      }

      assert "Update: Train service has resumed from Cleveland Circle to Coolidge Corner. Shuttle buses are still in effect from Kenmore to Copley." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "all clear with several other alerts is generic" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.AllClear{
        location: nil,
        other_active_alerts: [
          %AlertSummary.OtherActiveAlert{effect: :detour},
          %AlertSummary.OtherActiveAlert{effect: :delay}
        ],
        effect: alert.effect
      }

      assert "Update: Suspension has ended. Other disruptions are still in effect." ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end
  end

  describe "summary/2 standard" do
    test "delay with signal issue cause" do
      alert = build(:alert, effect: :delay, cause: :signal_issue)

      alert_summary = %AlertSummary.Standard{
        effect: :delay,
        timeframe: %Timeframe.Time{time: ~B[2026-03-12 14:00:00]},
        recurrence: nil
      }

      assert "Delays through 2:00 PM due to a signal issue" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "non-delay keeps until further notice timeframe" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.Standard{
        effect: :suspension,
        timeframe: %Timeframe.UntilFurtherNotice{},
        recurrence: nil
      }

      assert "Service suspended until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "upcoming delay" do
      alert = build(:alert, effect: :delay)

      alert_summary = %AlertSummary.Standard{
        effect: :delay,
        timeframe: %Timeframe.StartingLaterToday{time: ~B[2026-03-12 14:00:00]},
        recurrence: nil
      }

      assert "Delays starting 2:00 PM today" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "active recurring delay" do
      alert = build(:alert, effect: :delay, cause: :single_tracking)

      alert_summary = %AlertSummary.Standard{
        effect: :delay,
        timeframe: %Timeframe.TimeRange{
          start_time: %Timeframe.TimeRange.Time{time: ~B[2026-03-09 11:00:00]},
          end_time: %Timeframe.TimeRange.Time{time: ~B[2026-03-09 13:00:00]}
        },
        recurrence: %Recurrence.Daily{ending: %Timeframe.ThisWeek{time: ~B[2026-03-11 13:00:00]}}
      }

      assert "Delays from 11:00 AM to 1:00 PM daily until Wednesday due to single tracking" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "upcoming recurring delay" do
      alert = build(:alert, effect: :delay, cause: :single_tracking)

      alert_summary = %AlertSummary.Standard{
        effect: :delay,
        timeframe: %Timeframe.StartingLaterToday{time: ~B[2026-03-09 14:00:00]},
        recurrence: %Recurrence.SomeDays{
          ending: %Timeframe.ThisWeek{time: ~B[2026-03-13 16:00:00]}
        }
      }

      assert "Delays starting 2:00 PM today some days until Friday due to single tracking" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "single tracking delay at a specific stop" do
      alert = build(:alert, effect: :delay, cause: :single_tracking, severity: 5)

      alert_summary = %AlertSummary.Standard{
        effect: :delay,
        location: %Location.SingleStop{stop_name: "Ruggles"},
        timeframe: %Timeframe.Time{time: ~B[2026-03-09 13:00:00]},
        recurrence: nil
      }

      assert "Delays of about 20 minutes at Ruggles through 1:00 PM due to single tracking" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "daily shuttle between stops until further notice" do
      alert = build(:alert, effect: :shuttle)

      alert_summary = %AlertSummary.Standard{
        location: %Location.SuccessiveStops{
          start_stop_name: "Oak Grove",
          end_stop_name: "North Station"
        },
        timeframe: %Timeframe.UntilFurtherNotice{},
        recurrence: %Recurrence.Daily{}
      }

      assert "Shuttle buses from Oak Grove to North Station until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "station bypass until further notice" do
      alert = build(:alert, effect: :station_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :station_closure,
        location: %Location.AffectedStops{
          stops: ["Oak Grove", "North Station"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{},
        recurrence: %Recurrence.Daily{}
      }

      assert "Trains will not stop at Oak Grove and North Station until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "stop bypass until further notice" do
      alert = build(:alert, effect: :stop_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :stop_closure,
        location: %Location.AffectedStops{
          stops: ["Back Bay", "Ruggles"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{},
        recurrence: %Recurrence.Daily{}
      }

      assert "Buses will not stop at Back Bay and Ruggles until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end
  end

  describe "summary/2 trip-specific" do
    test "suspension" do
      alert = build(:alert, effect: :suspension, cause: :accident)

      alert_summary = %AlertSummary.TripSpecific{
        trip_identity: %TripSpecific.TripFrom{
          trip_time: ~B[2026-04-29 10:31:00],
          route_type: :commuter_rail,
          stop_name: "North Station"
        },
        effect: :suspension,
        effect_stops: [],
        is_today: true,
        cause: :accident,
        recurrence: %Recurrence.Daily{ending: %Timeframe.LaterDate{time: ~B[2026-04-29 10:31:00]}}
      }

      assert "10:31 AM train from North Station is suspended today due to an accident daily until Apr 29" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "downstream suspension" do
      alert = build(:alert, effect: :suspension, cause: :weather)

      alert_summary = %AlertSummary.TripSpecific{
        trip_identity: %TripSpecific.TripFrom{
          trip_time: ~B[2026-04-29 10:31:00],
          route_type: :commuter_rail,
          stop_name: "Concord"
        },
        effect: :suspension,
        effect_stops: ["Porter"],
        is_today: true,
        cause: :weather,
        recurrence: nil
      }

      assert "10:31 AM train from Concord will terminate at Porter today due to weather" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "this trip suspension" do
      alert = build(:alert, effect: :suspension, cause: :weather)

      alert_summary = %AlertSummary.TripSpecific{
        trip_identity: %TripSpecific.ThisTrip{
          route_type: :commuter_rail
        },
        effect: :suspension,
        effect_stops: nil,
        is_today: true,
        cause: :weather,
        recurrence: nil
      }

      assert "This train is suspended today due to weather" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end
  end

  describe "summary/2 trip-shuttle" do
    test "single trip shuttle" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.TripShuttle{
        trip_identity: %TripShuttle.SingleTrip{
          trip_time: ~B[2026-04-29 10:31:00],
          route_type: :commuter_rail,
          from_stop_name: "North Station"
        },
        start_stop_name: "North Station",
        end_stop_name: "Oak Grove",
        recurrence: %Recurrence.SomeDays{
          ending: %Timeframe.LaterDate{time: ~B[2026-04-29 10:31:00]}
        }
      }

      assert "10:31 AM train from North Station is replaced by shuttle buses from North Station to Oak Grove some days until Apr 29" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "single trip shuttle nil from stop " do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.TripShuttle{
        trip_identity: %TripShuttle.SingleTrip{
          trip_time: ~B[2026-04-29 10:31:00],
          route_type: :commuter_rail,
          from_stop_name: nil
        },
        start_stop_name: "North Station",
        end_stop_name: "Oak Grove",
        recurrence: %Recurrence.SomeDays{
          ending: %Timeframe.LaterDate{time: ~B[2026-04-29 10:31:00]}
        }
      }

      assert "Shuttle buses replace the 10:31 AM train from North Station to Oak Grove some days until Apr 29" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "downstream shuttle" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.TripShuttle{
        trip_identity: %TripShuttle.SingleTrip{
          trip_time: ~B[2026-04-29 10:31:00],
          route_type: :commuter_rail,
          from_stop_name: "Concord"
        },
        start_stop_name: "Porter",
        end_stop_name: "North Station",
        recurrence: nil
      }

      assert "10:31 AM train from Concord is replaced by shuttle buses from Porter to North Station" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "this trip shuttle" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.TripShuttle{
        trip_identity: %TripShuttle.ThisTrip{
          route_type: :commuter_rail
        },
        start_stop_name: "Porter",
        end_stop_name: "North Station",
        recurrence: nil
      }

      assert "Shuttle buses replace this train from Porter to North Station" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "multiple trip shuttle" do
      alert = build(:alert, effect: :suspension)

      alert_summary = %AlertSummary.TripShuttle{
        trip_identity: %TripShuttle.MultipleTrips{},
        start_stop_name: "North Station",
        end_stop_name: "Oak Grove",
        recurrence: %Recurrence.Daily{
          ending: %Timeframe.LaterDate{time: ~B[2026-04-29 10:31:00]}
        }
      }

      assert "Shuttle buses replace multiple trips from North Station to Oak Grove daily until Apr 29" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end
  end

  describe "summary/2 unknown" do
    test "fallback" do
      assert "test" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert_summary: %Unknown{fallback: "test"}},
                 "en"
               )
    end
  end

  describe "summary_trip_identity/1" do
    test "trip from" do
      assert "**10:31 AM** train from **Oak Grove**" =
               FormattedAlert.summary_trip_identity(%TripSpecific.TripFrom{
                 trip_time: ~B[2026-04-29 10:31:00],
                 route_type: :commuter_rail,
                 stop_name: "Oak Grove"
               })
    end

    test "trip to" do
      assert "**10:31 AM** train to **North Station**" =
               FormattedAlert.summary_trip_identity(%TripSpecific.TripTo{
                 trip_time: ~B[2026-04-29 10:31:00],
                 route_type: :commuter_rail,
                 headsign: "North Station"
               })
    end

    test "mutiple trips" do
      assert "Multiple trips" =
               FormattedAlert.summary_trip_identity(%TripSpecific.MultipleTrips{})
    end
  end

  describe "summary_trip_shuttle_identity/1" do
    test "one trip" do
      assert "**10:31 AM** train from **Oak Grove**" ==
               FormattedAlert.summary_trip_shuttle_identity(%TripShuttle.SingleTrip{
                 trip_time: ~B[2026-04-29 10:31:00],
                 route_type: :commuter_rail,
                 from_stop_name: "Oak Grove"
               })
    end

    test "multiple trips" do
      assert "multiple trips" ==
               FormattedAlert.summary_trip_shuttle_identity(%TripShuttle.MultipleTrips{})
    end
  end

  describe "summary standard stops skipped" do
    test "one stops skipped" do
      alert = build(:alert, effect: :stop_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :stop_closure,
        location: %Location.AffectedStops{
          stops: ["Back Bay"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{}
      }

      assert "Buses will not stop at Back Bay until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "two stops skipped" do
      alert = build(:alert, effect: :stop_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :stop_closure,
        location: %Location.AffectedStops{
          stops: ["Back Bay", "Ruggles"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{}
      }

      assert "Buses will not stop at Back Bay and Ruggles until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "three stops skipped" do
      alert = build(:alert, effect: :stop_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :stop_closure,
        location: %Location.AffectedStops{
          stops: ["Back Bay", "Ruggles", "Hyde Park"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{}
      }

      assert "Buses will not stop at Back Bay, Ruggles, and Hyde Park until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end

    test "multiple stops skipped" do
      alert = build(:alert, effect: :stop_closure)

      alert_summary = %AlertSummary.Standard{
        effect: :stop_closure,
        location: %Location.AffectedStops{
          stops: ["Back Bay", "Ruggles", "Hyde Park", "Readville"]
        },
        timeframe: %Timeframe.UntilFurtherNotice{}
      }

      assert "Buses will not stop at multiple stops until further notice" ==
               FormattedAlert.summary(
                 %FormattedAlert{alert: alert, alert_summary: alert_summary},
                 "en"
               )
    end
  end

  test "one stops skipped upcoming" do
    alert = build(:alert, effect: :dock_closure)

    alert_summary = %AlertSummary.Standard{
      effect: :dock_closure,
      location: %Location.AffectedStops{
        stops: ["Long Wharf"]
      },
      timeframe: %Timeframe.StartingTomorrow{}
    }

    assert "Ferries will not stop at Long Wharf starting tomorrow" ==
             FormattedAlert.summary(
               %FormattedAlert{alert: alert, alert_summary: alert_summary},
               "en"
             )
  end
end
