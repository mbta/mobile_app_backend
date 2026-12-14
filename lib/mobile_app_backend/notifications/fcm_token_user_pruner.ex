defmodule MobileAppBackend.Notifications.FcmTokenUserPruner do
  @moduledoc """
  FCM Tokens have been transitioned to FCM Installation IDs.

  When a user's device was upgraded to use FCM Installation ID, a user record is inserted.
  This means we temporarily are double counting users in our reporting. The old user record
  is deleted only after we try and fail to send a notification to that old token.
  For more accurate user stats reporting, this worker proactively deletes user records
  that have an FCM Token and fail due to an invalid token.
  """
  use Oban.Worker,
    unique: [fields: [:worker], period: :infinity, states: :incomplete],
    max_attempts: 1

  import Ecto.Query
  require Logger
  alias MobileAppBackend.Notifications.GCPToken
  alias MobileAppBackend.Notifications.Subscription
  alias MobileAppBackend.Repo
  alias MobileAppBackend.User
  alias Util.GCP.FCM

  @fcm_project Application.compile_env!(:mobile_app_backend, [Util.GCP.FCM, :project])

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    max_to_prune = Map.get(args, "max_to_prune", 250)

    fcm_token_users =
      Repo.all(
        from u in User,
          join: s in Subscription,
          on: s.user_id == u.id,
          where: not is_nil(u.fcm_token),
          distinct: u.id
      )

    gcp_token = GCPToken.get_token()

    counts =
      Enum.reduce_while(fcm_token_users, {0, 0}, fn user, {acc_deleted, acc_checked} ->
        result =
          FCM.send(
            gcp_token,
            @fcm_project,
            %{
              validate_only: true,
              message: %FCM.Message{token: user.fcm_token}
            }
          )

        deleted_user? = delete_invalid_token_user(result, user)
        acc_deleted = acc_deleted + deleted_user?

        if acc_deleted >= max_to_prune do
          Logger.info("Deleted #{acc_deleted} invalid FCM token users so far")
          {:halt, {acc_deleted, acc_checked + 1}}
        else
          {:cont, {acc_deleted, acc_checked + 1}}
        end
      end)

    Logger.info(
      "#{__MODULE__} fcm_token_count_deleted=#{elem(counts, 0)} fcm_token_count_checked=#{elem(counts, 1)}"
    )
  end

  defp delete_invalid_token_user(result, user) do
    if FCM.invalid_token?(result) do
      case Repo.delete(user, allow_stale: true) do
        {:ok, _user} -> 1
        {:error, _changeset} -> 0
      end
    else
      0
    end
  end
end
