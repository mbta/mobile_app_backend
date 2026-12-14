defmodule MobileAppBackend.Notifications.FcmTokenUserPrunerTest do
  use MobileAppBackend.DataCase, async: false
  use Oban.Testing, repo: MobileAppBackend.Repo
  import ExUnit.CaptureLog
  import Test.Support.Helpers
  alias MobileAppBackend.Notifications.FcmTokenUserPruner
  alias MobileAppBackend.Notifications.GCPToken
  alias MobileAppBackend.NotificationsFactory
  alias MobileAppBackend.User

  setup do
    reassign_persistent_term(GCPToken.default_key(), %GCPToken.StoredToken{
      token: "gcp_token",
      expires: ~U[9999-12-31 23:59:59Z]
    })

    set_log_level(:info)
    :ok
  end

  setup {Req.Test, :verify_on_exit!}

  test "checks subscribed users with FCM tokens once and deletes only invalid tokens" do
    invalid_token_user =
      NotificationsFactory.insert(:user_with_old_token, fcm_token: "invalid-token")

    valid_token_user =
      NotificationsFactory.insert(:user_with_old_token, fcm_token: "valid-token")

    tokenless_user = NotificationsFactory.insert(:user)

    unsubscribed_user =
      NotificationsFactory.insert(:user_with_old_token, fcm_token: "unsubscribed-token")

    NotificationsFactory.insert(:notification_subscription, user_id: invalid_token_user.id)
    NotificationsFactory.insert_list(2, :notification_subscription, user_id: valid_token_user.id)
    NotificationsFactory.insert(:notification_subscription, user_id: tokenless_user.id)

    Req.Test.expect(Util.GCP, 2, fn conn ->
      assert conn.method == "POST"

      assert conn.body_params["validate_only"] == true
      token = conn.body_params["message"]["token"]
      assert token in ["invalid-token", "valid-token"]

      if token == "invalid-token" do
        Plug.Conn.put_status(conn, :not_found) |> Req.Test.json(%{})
      else
        Req.Test.json(conn, %{})
      end
    end)

    log =
      capture_log([level: :info], fn ->
        assert :ok = perform_job(FcmTokenUserPruner, %{})
      end)

    assert Repo.get(User, invalid_token_user.id) == nil
    assert Repo.get!(User, valid_token_user.id)
    assert Repo.get!(User, tokenless_user.id)
    assert Repo.get!(User, unsubscribed_user.id)
    assert log =~ "fcm_token_count_deleted=1 fcm_token_count_checked=2"
  end

  test "respects the max_to_prune limit" do
    users = NotificationsFactory.insert_list(2, :user_with_old_token)

    for user <- users do
      NotificationsFactory.insert(:notification_subscription, user_id: user.id)
    end

    Req.Test.expect(Util.GCP, 1, fn conn ->
      Plug.Conn.put_status(conn, :not_found) |> Req.Test.json(%{})
    end)

    log =
      capture_log([level: :info], fn ->
        assert :ok = perform_job(FcmTokenUserPruner, %{"max_to_prune" => 1})
      end)

    assert Repo.all(User) |> Enum.count() == 1
    assert log =~ "fcm_token_count_deleted=1"
  end
end
