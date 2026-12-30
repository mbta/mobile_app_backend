defmodule MobileAppBackend.MapFriendlyRouteShapeTest do
  use ExUnit.Case, async: true
  alias MobileAppBackend.MapFriendlyRouteShape
  alias MobileAppBackend.RouteSegment

  import MobileAppBackend.Factory

  describe "non_overlapping_segments/3" do
    test "groups route segments by route_pattern id and associates with shape" do
      %{stop_ids: rp1_segment1_stop_ids} =
        rp1_segment1 = %RouteSegment{
          id: "rp1s1",
          source_route_pattern_id: "rp1",
          source_route_id: "RL",
          stop_ids: ["rp1_segment1_stop1", "rp1_segment1_stop2"]
        }

      %{stop_ids: rp1_segment2_stop_ids} =
        rp1_segment2 = %RouteSegment{
          id: "rp1s2",
          source_route_pattern_id: "rp1",
          source_route_id: "RL",
          stop_ids: ["rp1_segment2_stop1", "rp1_segment2_stop2"]
        }

      %{stop_ids: rp2_segment1_stop_ids} =
        rp2_segment1 = %RouteSegment{
          id: "rp2s1",
          source_route_pattern_id: "rp2",
          source_route_id: "OL",
          stop_ids: ["rp2_segment1_stop1", "rp2_segment1_stop2"]
        }

      rp1 =
        build(:route_pattern, %{
          id: "rp1",
          representative_trip_id: "rp1_trip",
          sort_order: 2,
          direction_id: 0
        })

      rp2 =
        build(:route_pattern, %{
          id: "rp2",
          representative_trip_id: "rp2_trip",
          sort_order: 1,
          direction_id: 1
        })

      rp1_trip = build(:trip, %{id: "rp1_trip", shape_id: "rp1_shape"})
      rp2_trip = build(:trip, %{id: "rp2_trip", shape_id: "rp2_shape"})

      rp1_shape = build(:shape, %{id: "rp1_shape"})
      rp2_shape = build(:shape, %{id: "rp2_shape"})

      assert [
               %MapFriendlyRouteShape{
                 source_route_pattern_id: "rp2",
                 source_route_id: "OL",
                 direction_id: 1,
                 shape: ^rp2_shape,
                 route_segments: [
                   %{
                     stop_ids: ^rp2_segment1_stop_ids
                   }
                 ]
               },
               %MapFriendlyRouteShape{
                 source_route_pattern_id: "rp1",
                 source_route_id: "RL",
                 direction_id: 0,
                 shape: ^rp1_shape,
                 route_segments: [
                   %{
                     stop_ids: ^rp1_segment1_stop_ids
                   },
                   %{
                     stop_ids: ^rp1_segment2_stop_ids
                   }
                 ]
               }
             ] =
               MapFriendlyRouteShape.from_segments(
                 [rp1_segment1, rp2_segment1, rp1_segment2],
                 %{
                   rp1.id => rp1,
                   rp2.id => rp2
                 },
                 %{
                   rp1_trip.id => rp1_trip,
                   rp2_trip.id => rp2_trip
                 },
                 %{
                   rp1_shape.id => rp1_shape,
                   rp2_shape.id => rp2_shape
                 }
               )
    end

    test "associates transfer shapes by route and preserves alertable stop segments" do
      route_pattern =
        build(:route_pattern,
          id: "rp",
          route_id: "Green-B",
          representative_trip_id: "trip",
          direction_id: 0
        )

      trip = build(:trip, id: "trip", route_id: "Green-B", shape_id: "shape")
      shape = build(:shape, id: "shape")

      route_segment = %RouteSegment{
        id: "rp-segment",
        source_route_pattern_id: route_pattern.id,
        source_route_id: route_pattern.route_id,
        stop_ids: ["stop"]
      }

      transfer_stop = build(:stop, id: "transfer-child", parent_station_id: "transfer-parent")
      transfer_parent = build(:stop, id: "transfer-parent")
      transfer_shape = build(:shape, id: "transfer-shape")

      transferred_trip =
        build(:trip,
          id: "transferred-trip",
          route_id: "Red",
          route_pattern_id: "transferred-rp",
          direction_id: 1,
          shape_id: transfer_shape.id,
          stop_ids: [transfer_stop.id]
        )

      transfers_by_trip = %{
        trip.id => [
          %{
            trip: transferred_trip,
            shape: transfer_shape,
            stops_by_id: %{
              transfer_stop.id => transfer_stop,
              transfer_parent.id => transfer_parent
            }
          }
        ]
      }

      assert [
               %MapFriendlyRouteShape{
                 transfer_shapes: [
                   %{
                     route_id: "Red",
                     route_shapes: [
                       %MapFriendlyRouteShape{
                         source_route_pattern_id: "transferred-rp",
                         source_route_id: "Red",
                         direction_id: 1,
                         shape: ^transfer_shape,
                         route_segments: [
                           %RouteSegment{
                             source_route_pattern_id: "transferred-rp",
                             source_route_id: "Red",
                             stop_ids: ["transfer-parent"]
                           }
                         ],
                         transfer_shapes: []
                       }
                     ]
                   }
                 ]
               }
             ] =
               MapFriendlyRouteShape.from_segments(
                 [route_segment],
                 %{route_pattern.id => route_pattern},
                 %{trip.id => trip},
                 %{shape.id => shape},
                 transfers_by_trip
               )
    end
  end
end
