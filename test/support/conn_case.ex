defmodule HivexWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use HivexWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  alias Hivex.Accounts.Guardian

  using do
    quote do
      # The default endpoint for testing
      @endpoint HivexWeb.Endpoint

      use HivexWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import HivexWeb.ConnCase
    end
  end

  setup tags do
    Hivex.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end

  @doc """
  Setup helper that registers and logs in users.

      setup :register_and_log_in_user

  It stores an updated connection and a registered user in the
  test context.
  """
  def register_and_log_in_user(%{conn: conn} = context) do
    register_and_log_in(conn, context, Hivex.AccountsFixtures.user_fixture())
  end

  @doc """
  Setup helper that registers and logs in a super user.

      setup :register_and_log_in_super_user

  Same as `register_and_log_in_user/1`, but the user has the `super` flag set,
  which is required by the routes piped through `:ensure_super`.
  """
  def register_and_log_in_super_user(%{conn: conn} = context) do
    register_and_log_in(conn, context, Hivex.AccountsFixtures.super_user_fixture())
  end

  defp register_and_log_in(conn, context, user) do
    scope = Hivex.Accounts.Scope.for_user(user)

    opts =
      context
      |> Map.take([:token_authenticated_at])
      |> Enum.into([])

    %{conn: log_in_user(conn, user, opts), user: user, scope: scope}
  end

  @doc """
  Logs the given `user` into the `conn`.

  It returns an updated `conn`.

  Works only thanks to `VerifySession` in the router.
  """
  def log_in_user(conn, user, _opts \\ []) do
    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Guardian.Plug.sign_in(user)
  end
end
