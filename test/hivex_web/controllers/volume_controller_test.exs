defmodule HivexWeb.VolumeControllerTest do
  use HivexWeb.ConnCase

  import Hivex.VolumesFixtures
  import Hivex.WorkersFixtures

  @create_attrs %{
    name: "some name"
  }
  @invalid_attrs %{name: nil}

  setup :register_and_log_in_user

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:create_worker_scope]

    test "lists all volumes", %{conn: conn, worker: worker} do
      conn = get(conn, ~p"/api/v1/workers/#{worker}/volumes")
      assert json_response(conn, 200)["data"] == []
    end
  end

  describe "create volume" do
    setup [:create_worker_scope]

    test "renders volume when data is valid", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/volumes", volume: @create_attrs)
      assert %{"id" => id} = json_response(conn, 201)["data"]

      conn = get(conn, ~p"/api/v1/volumes/#{id}")

      assert %{
               "id" => ^id,
               "name" => "some name"
             } = json_response(conn, 200)["data"]
    end

    test "renders errors when data is invalid", %{conn: conn, worker: worker} do
      conn = post(conn, ~p"/api/v1/workers/#{worker}/volumes", volume: @invalid_attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end
  end

  describe "delete volume" do
    setup [:create_volume]

    test "deletes chosen volume", %{conn: conn, volume: volume} do
      conn = delete(conn, ~p"/api/v1/volumes/#{volume}")
      assert response(conn, 204)

      assert_error_sent 404, fn ->
        get(conn, ~p"/api/v1/volumes/#{volume}")
      end
    end
  end

  defp create_volume(%{scope: scope}) do
    volume = volume_fixture(scope |> worker_scope_fixture())

    %{volume: volume}
  end

  defp create_worker_scope(%{scope: scope}) do
    worker_scope = worker_scope_fixture(scope)

    %{
      worker_scope: worker_scope,
      worker: worker_scope.worker,
      image: created_image_fixture(worker_scope)
    }
  end
end
