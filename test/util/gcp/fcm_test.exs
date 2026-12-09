defmodule Util.GCP.FCMTest do
  use ExUnit.Case, async: true
  alias Util.GCP.FCM

  setup {Req.Test, :verify_on_exit!}

  test "sends a message to the FCM API" do
    Req.Test.expect(Util.GCP, fn conn ->
      assert conn.method == "POST"

      assert Plug.Conn.request_url(conn) ==
               "https://fcm.googleapis.com/v1/projects/test-project/messages:send"

      assert Plug.Conn.get_req_header(conn, "authorization") == ["Bearer access-token"]
      assert conn.body_params["validate_only"] == true
      assert conn.body_params["message"]["token"] == "fcm-token"

      Req.Test.json(conn, %{"name" => "projects/test-project/messages/123"})
    end)

    assert {:ok,
            %Req.Response{status: 200, body: %{"name" => "projects/test-project/messages/123"}}} =
             FCM.send("access-token", "projects/test-project", %{
               validate_only: true,
               message: %FCM.Message{token: "fcm-token"}
             })
  end

  test "recognizes a deleted FCM token" do
    assert FCM.invalid_token?({:ok, %Req.Response{status: 404}})
  end

  test "recognizes an unregistered APNs token" do
    response = %Req.Response{
      status: 400,
      body: %{
        "error" => %{
          "details" => [
            %{
              "@type" => "type.googleapis.com/google.firebase.fcm.v1.ApnsError",
              "statusCode" => 410
            }
          ]
        }
      }
    }

    assert FCM.invalid_token?({:ok, response})
  end

  test "does not mark other responses or request errors as invalid tokens" do
    assert not FCM.invalid_token?({:ok, %Req.Response{status: 200}})
    assert not FCM.invalid_token?({:ok, %Req.Response{status: 400, body: %{"error" => %{}}}})
    assert not FCM.invalid_token?({:error, RuntimeError.exception("request failed")})
  end
end
